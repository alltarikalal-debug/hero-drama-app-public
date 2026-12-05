import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:drama_now/services/api/api_exception.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/api/token_store.dart';
import 'package:drama_now/services/system/device_id_service.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:drama_now/services/time_service.dart';

typedef FirebaseReExchange = Future<bool> Function();

/// HTTP client for DramaNow `/api/v1` (Bearer JWT + envelope unwrap).
/// Dio refuses a base URL without a host on Android/iOS ("Must be a valid URL
/// on platforms other than Web"). With no server configured the base is empty,
/// so use a placeholder host. Offline requests never leave the device: the
/// FallbackAdapter answers them from the bundled library.
String apiBaseWithPath(String baseUrl) => baseUrl.isEmpty
    ? 'http://offline.invalid/api/v1'
    : '$baseUrl/api/v1';

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  Dio? _dio;
  FirebaseReExchange? onRefreshFailedReExchange;
  bool _refreshing = false;

  /// Whether the most recent [_tryRefreshOrReExchange] attempt PROVED the
  /// stored refresh token dead: the server answered the /auth/refresh
  /// request with a client-error rejection (400/401/403), i.e. it refused
  /// the refresh token itself. A transport failure (no response), a 5xx,
  /// or a malformed success body leaves this false — recovery was
  /// impossible or inconclusive, NOT a rejection. Reset at the start of
  /// every recovery attempt and by [reset]. Consumed by
  /// AuthService.restoreSession, which clears the stored session only on
  /// this proof (F1 repair: T1 note 1).
  bool _refreshRejectedByServer = false;
  bool get refreshRejectedByServer => _refreshRejectedByServer;

  // --- Round 4: global maintenance handling ---------------------------------
  /// Invoked ONCE per maintenance episode when any request fails with
  /// 503 MAINTENANCE, so the app shell can route to the MaintenanceScreen.
  /// Set by bootstrap to a navigator push. The latch stops a burst of
  /// failing requests from stacking maintenance screens; the screen clears
  /// it via [clearMaintenanceLatch] after a successful /config re-check,
  /// so a LATER maintenance episode routes again.
  void Function()? onMaintenance;
  bool _maintenanceLatched = false;

  void clearMaintenanceLatch() => _maintenanceLatched = false;

  void _noteMaintenance(ApiException e) {
    if (e.statusCode != 503 || e.code != 'MAINTENANCE') return;
    if (_maintenanceLatched) return;
    _maintenanceLatched = true;
    final hook = onMaintenance;
    if (hook != null) {
      try {
        hook();
      } catch (_) {/* routing must never break error handling */}
    }
  }

  // Device context. The API's `mobile.context` middleware keeps
  // `users.platform` / `app_version` / `locale` and the `user_devices` row
  // current from these headers; without them every mobile account lands in the
  // panel with those columns null. Cached because the request interceptor is
  // synchronous and both lookups are async.
  String? _appVersion;
  String? _deviceId;
  Future<void>? _priming;

  /// Resolves the device headers once. Safe to call repeatedly; awaiting it
  /// during start-up means the very first request already carries them.
  Future<void> primeContext() {
    return _priming ??= _resolveContext();
  }

  Future<void> _resolveContext() async {
    try {
      _appVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {/* header is optional — the server tolerates its absence */}
    try {
      _deviceId = await DeviceIdService.instance.getDeviceId();
    } catch (_) {}
  }

  String get _platform {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform.name; // android | iOS | macOS | …
  }

  Dio get dio {
    _dio ??= _createDio();
    return _dio!;
  }

  void reset() {
    _dio?.close(force: true);
    _dio = null;
    _refreshRejectedByServer = false;
  }

  Dio _createDio() {
    final baseUrl =
        RemoteConfigService.instance.apiBaseUrl.replaceAll(RegExp(r'/$'), '');
    final dio = Dio(
      BaseOptions(
        baseUrl: apiBaseWithPath(baseUrl),
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json'
        },
      ),
    );

    dio.httpClientAdapter = FallbackAdapter(dio.httpClientAdapter);

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = TokenStore.instance.accessToken;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers['X-Platform'] = _platform;
          options.headers['X-Locale'] =
              ui.PlatformDispatcher.instance.locale.languageCode;
          if (_appVersion != null) {
            options.headers['X-App-Version'] = _appVersion;
          }
          if (_deviceId != null) {
            options.headers['X-Device-Id'] = _deviceId;
          } else {
            // Not yet resolved: kick the lookup off so the next request has it
            // rather than blocking this one.
            unawaited(primeContext());
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          // Anchor the client economy's clock to the server (U4): the
          // backend stamps every response with X-Server-Time-Ms.
          TimeService.instance.captureFromHeaders(response.headers.map);
          handler.next(response);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401 && !_refreshing) {
            final recovered = await _tryRefreshOrReExchange();
            if (recovered) {
              try {
                final opts = error.requestOptions;
                opts.headers['Authorization'] =
                    'Bearer ${TokenStore.instance.accessToken}';
                final clone = await dio.fetch(opts);
                return handler.resolve(clone);
              } catch (e) {
                return handler.next(error);
              }
            }
          }
          handler.next(error);
        },
      ),
    );

    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(requestBody: false, responseBody: false, error: true),
      );
    }

    return dio;
  }

  Future<bool> _tryRefreshOrReExchange() async {
    if (_refreshing) return false;
    _refreshing = true;
    _refreshRejectedByServer = false;
    try {
      final refresh = TokenStore.instance.refreshToken;
      if (refresh != null && refresh.isNotEmpty) {
        try {
          final baseUrl = RemoteConfigService.instance.apiBaseUrl
              .replaceAll(RegExp(r'/$'), '');
          final bare = Dio(
            BaseOptions(
              baseUrl: apiBaseWithPath(baseUrl),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            ),
          );
          bare.httpClientAdapter = FallbackAdapter(bare.httpClientAdapter);
          final res = await bare.post(
            '/auth/refresh',
            data: {'refreshToken': refresh},
          );
          final data = _unwrap(res.data);
          final tokens = data['tokens'] as Map<String, dynamic>?;
          final user = data['user'] as Map<String, dynamic>?;
          if (tokens != null && user != null) {
            // F1 fix (R15-C2): a refresh answered by the offline mock
            // returns the bundled demo credentials ("mock-access" /
            // "mock-refresh"). Saving them would overwrite the real JWT
            // pair — and because the refresh "succeeded", the Firebase
            // re-exchange below would never run. Treat mock tokens as a
            // failed refresh: keep the stored pair and fall through to
            // the re-exchange.
            if (TokenStore.isMockCredential(
                    tokens['accessToken'] as String?) ||
                TokenStore.isMockCredential(
                    tokens['refreshToken'] as String?)) {
              debugPrint(
                  '⚠️ Token refresh answered by offline mock — keeping real credentials, trying re-exchange');
            } else {
              await TokenStore.instance.save(
                accessToken: tokens['accessToken'] as String,
                refreshToken: tokens['refreshToken'] as String,
                webUserId: user['id'] as String,
              );
              return true;
            }
          }
        } catch (e) {
          // F1 repair (T1 note 1): record WHEN this failure proves the
          // stored refresh token dead — the server answered the refresh
          // request with a client-error rejection (400/401/403). A
          // transport failure (e.response == null, e.g. connectivity
          // dropped mid-recovery) or a 5xx proves nothing about the
          // session and leaves the flag false.
          if (e is DioException) {
            final sc = e.response?.statusCode;
            if (sc == 400 || sc == 401 || sc == 403) {
              _refreshRejectedByServer = true;
            }
          }
          debugPrint('⚠️ Token refresh failed: $e');
        }
      }

      final reExchange = onRefreshFailedReExchange;
      if (reExchange != null) {
        return await reExchange();
      }
      return false;
    } finally {
      _refreshing = false;
    }
  }

  Map<String, dynamic> _unwrap(dynamic body) {
    if (body is! Map) {
      throw ApiException('INVALID_RESPONSE', 'Expected JSON object');
    }
    final map = Map<String, dynamic>.from(body);
    final error = map['error'];
    if (error != null) {
      if (error is Map) {
        throw ApiException(
          (error['code'] as String?) ?? 'API_ERROR',
          (error['message'] as String?) ?? 'Request failed',
        );
      }
      throw ApiException('API_ERROR', error.toString());
    }
    final data = map['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ApiException('INVALID_RESPONSE', 'Missing data envelope');
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await dio.get(path, queryParameters: query);
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await dio.post(path, data: data, queryParameters: query);
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? data,
  }) async {
    try {
      final res = await dio.patch(path, data: data);
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  Future<Map<String, dynamic>> delete(String path) async {
    try {
      final res = await dio.delete(path);
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  /// POST without requiring an existing Bearer token (e.g. auth/firebase).
  Future<Map<String, dynamic>> postUnauthenticated(
    String path, {
    Object? data,
  }) async {
    final baseUrl =
        RemoteConfigService.instance.apiBaseUrl.replaceAll(RegExp(r'/$'), '');
    final bare = Dio(
      BaseOptions(
        baseUrl: apiBaseWithPath(baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    bare.httpClientAdapter = FallbackAdapter(bare.httpClientAdapter);
    try {
      final res = await bare.post(path, data: data);
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  /// Transport-level tag for a failed request, so the UI can tell "no
  /// connection" from "slow" from "the server broke" instead of showing a blank
  /// screen. Server-sent error envelopes keep their own code.
  static String _transportCode(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'TIMEOUT';
      case DioExceptionType.connectionError:
        return 'OFFLINE';
      case DioExceptionType.badResponse:
        final st = e.response?.statusCode ?? 0;
        return st >= 500 ? 'SERVER' : 'HTTP_ERROR';
      case DioExceptionType.badCertificate:
        return 'OFFLINE';
      case DioExceptionType.cancel:
        return 'HTTP_ERROR';
      case DioExceptionType.unknown:
        final inner = e.error;
        if (inner is SocketException || inner is HandshakeException) {
          return 'OFFLINE';
        }
        if (inner is TimeoutException) return 'TIMEOUT';
        return 'HTTP_ERROR';
      default:
        return 'HTTP_ERROR';
    }
  }

  ApiException _fromDio(DioException e) {
    final data = e.response?.data;
    final ApiException out;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      out = ApiException(
        (err['code'] as String?) ?? 'HTTP_ERROR',
        (err['message'] as String?) ?? e.message ?? 'Request failed',
        statusCode: e.response?.statusCode,
      );
    } else {
      out = ApiException(
        _transportCode(e),
        e.message ?? 'Request failed',
        statusCode: e.response?.statusCode,
      );
    }
    _noteMaintenance(out);
    return out;
  }
}
