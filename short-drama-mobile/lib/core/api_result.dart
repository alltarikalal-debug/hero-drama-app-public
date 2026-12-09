import 'dart:async';
import 'dart:io';

import '../services/api/api_exception.dart';

/// Why a data-layer call failed, in the terms the UI can act on.
///
/// Mirrors the classification in `classifyNetError` (core/net_error.dart),
/// plus [unauthorized], which the playback layer already distinguishes:
/// a 401 means "sign in", not "the server broke".
enum ApiErrorKind {
  /// No usable connection: offline, host unreachable, TLS failure.
  offline,

  /// Connected, but the request timed out.
  slow,

  /// The server answered with an error (5xx or a SERVER envelope).
  server,

  /// The server refused the session (401 / UNAUTHORIZED).
  unauthorized,

  /// Anything that could not be classified.
  unknown,
}

/// A classified failure from the data layer: what kind of problem it was,
/// a human-readable message, and the wire details (server code / HTTP
/// status) when they exist.
class ApiError {
  const ApiError({
    required this.kind,
    required this.message,
    this.code,
    this.statusCode,
    this.cause,
  });

  final ApiErrorKind kind;
  final String message;

  /// The server/wire error code (e.g. `OFFLINE`, `UNAUTHORIZED`), if any.
  final String? code;

  /// The HTTP status code, if the server answered at all.
  final int? statusCode;

  /// The original error this was classified from, when there is one.
  final Object? cause;

  /// Classifies any error thrown by the API layer into an [ApiError].
  /// An [ApiError] passes through unchanged; an [ApiException] keeps its
  /// code, message and status.
  factory ApiError.from(Object error) {
    if (error is ApiError) return error;
    if (error is ApiException) {
      final kind = switch (error.code) {
        'OFFLINE' || 'NO_CONNECTION' => ApiErrorKind.offline,
        'TIMEOUT' => ApiErrorKind.slow,
        'UNAUTHORIZED' => ApiErrorKind.unauthorized,
        _ => error.statusCode == 401
            ? ApiErrorKind.unauthorized
            : (error.code == 'SERVER' ||
                    (error.statusCode != null && error.statusCode! >= 500))
                ? ApiErrorKind.server
                : ApiErrorKind.unknown,
      };
      return ApiError(
        kind: kind,
        message: error.message,
        code: error.code,
        statusCode: error.statusCode,
        cause: error,
      );
    }
    if (error is SocketException || error is HandshakeException) {
      return ApiError(
        kind: ApiErrorKind.offline,
        message: error.toString(),
        cause: error,
      );
    }
    if (error is TimeoutException) {
      return ApiError(
        kind: ApiErrorKind.slow,
        message: error.toString(),
        cause: error,
      );
    }
    return ApiError(
      kind: ApiErrorKind.unknown,
      message: error.toString(),
      cause: error,
    );
  }

  /// The [ApiException] this failure came from, or an equivalent one built
  /// from the wire details. Lets a failure travel through channels that
  /// expect an exception (a Riverpod provider future, a FutureBuilder)
  /// and still classify correctly in `classifyNetError` /
  /// `NetworkStateView`.
  ApiException get asException => cause is ApiException
      ? cause as ApiException
      : ApiException(code ?? 'API_ERROR', message, statusCode: statusCode);

  @override
  String toString() =>
      'ApiError($kind, code: $code, status: $statusCode): $message';
}

/// The typed outcome of a data-layer call: either an [ApiSuccess] carrying
/// the value, or an [ApiFailure] carrying an [ApiError].
///
/// This exists so a failed request can never again collapse into the same
/// shape as a legitimately empty one: an empty list is a success with an
/// empty value; a failure is a failure, with a kind and a message the UI
/// can render (see `NetworkStateView`).
sealed class ApiResult<T> {
  const ApiResult();

  bool get isSuccess => this is ApiSuccess<T>;
  bool get isFailure => this is ApiFailure<T>;

  /// The value on success, null on failure.
  T? get valueOrNull => switch (this) {
        ApiSuccess<T>(:final value) => value,
        ApiFailure<T>() => null,
      };

  /// The error on failure, null on success.
  ApiError? get errorOrNull => switch (this) {
        ApiSuccess<T>() => null,
        ApiFailure<T>(:final error) => error,
      };

  /// The value on success; on failure, throws the failure as an
  /// [ApiException] (see [ApiError.asException]). For callers whose error
  /// channel is a future — Riverpod providers above all — so their
  /// existing error states keep working unchanged.
  T get requireValue => switch (this) {
        ApiSuccess<T>(:final value) => value,
        ApiFailure<T>(:final error) => throw error.asException,
      };

  /// The value on success, or [fallback] on failure. For ambient callers
  /// that deliberately degrade to a default — the failure stays visible
  /// at the call site instead of hiding inside the service.
  T valueOr(T fallback) => switch (this) {
        ApiSuccess<T>(:final value) => value,
        ApiFailure<T>() => fallback,
      };

  /// Transforms the success value; a failure propagates unchanged.
  ApiResult<R> map<R>(R Function(T value) transform) => switch (this) {
        ApiSuccess<T>(:final value) => ApiSuccess<R>(transform(value)),
        ApiFailure<T>(:final error) => ApiFailure<R>(error),
      };

  /// Collapses both cases into one value.
  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(ApiError error) onFailure,
  }) =>
      switch (this) {
        ApiSuccess<T>(:final value) => onSuccess(value),
        ApiFailure<T>(:final error) => onFailure(error),
      };
}

/// A data-layer call that succeeded. [value] may legitimately be empty
/// (an empty list, a null "nothing to claim") — that is not a failure.
class ApiSuccess<T> extends ApiResult<T> {
  const ApiSuccess(this.value);

  final T value;

  @override
  String toString() => 'ApiSuccess($value)';
}

/// A data-layer call that failed. [error] says what kind of failure it
/// was; there is no value to mistake for an empty result.
class ApiFailure<T> extends ApiResult<T> {
  const ApiFailure(this.error);

  final ApiError error;

  @override
  String toString() => 'ApiFailure($error)';
}

/// Runs [body] and captures its outcome as an [ApiResult]: a returned
/// value becomes an [ApiSuccess]; anything thrown becomes an [ApiFailure]
/// classified by [ApiError.from]. The data layer's one replacement for
/// `try { … } catch (_) { return empty; }`.
Future<ApiResult<T>> apiGuard<T>(Future<T> Function() body) async {
  try {
    return ApiSuccess<T>(await body());
  } catch (e) {
    return ApiFailure<T>(ApiError.from(e));
  }
}
