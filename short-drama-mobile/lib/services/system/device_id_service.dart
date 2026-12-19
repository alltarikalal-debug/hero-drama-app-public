import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:uuid/uuid.dart';

class DeviceIdService {
  static final DeviceIdService _instance = DeviceIdService._internal();
  static DeviceIdService get instance => _instance;

  DeviceIdService._internal();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  final Uuid _uuid = const Uuid();

  String? _cachedDeviceId;
  static const String _storageKey = 'device_unique_identity';

  /// The key this install is known by on the server.
  ///
  /// A per-install UUID, generated once and kept in secure storage. It used to be
  /// Android's Build.ID, which is the same string on every device running that
  /// build: on 2026-12-19 one test device had collected 18 guest rows under it,
  /// with balances from 30 to 58, and POST /auth/guest answered with whichever
  /// row was oldest - so an install could be shown another install's coins,
  /// unlocks and history. A key that names an install has to be generated for the
  /// install, never read off a platform property.
  Future<String> getDeviceId() async {
    if (_cachedDeviceId != null) {
      return _cachedDeviceId!;
    }
    final deviceId = await _getFromStorageOrGenerate();
    _cachedDeviceId = deviceId;
    debugPrint('📱 Device ID resolved: $deviceId');
    return deviceId;
  }

  /// The key builds before 2026-12-19 sent: Android Build.ID, shared by every
  /// install of the same build.
  ///
  /// It is sent ONCE, as `legacyDeviceId` on the guest call, so the server can
  /// move the row that key resolved to onto this install's own key instead of
  /// leaving the coins, unlocks and history behind on an orphaned row. It is not
  /// used as an identity anywhere else. Null on every other platform.
  Future<String?> legacyDeviceId() async {
    try {
      if (!Platform.isAndroid) return null;
      final info = await _deviceInfo.androidInfo;
      final id = info.id;
      return (id.isEmpty || id == 'unknown') ? null : id;
    } catch (_) {
      return null;
    }
  }

  /// Helper: Check Secure Storage or Generate new UUID
  Future<String> _getFromStorageOrGenerate() async {
    // 1. Try to read from Secure Storage
    String? storedId;
    try {
      storedId = await _storage.read(key: _storageKey);
    } catch (e) {
      debugPrint('⚠️ Error reading secure storage: $e');
    }

    if (storedId != null && storedId.isNotEmpty) {
      return storedId;
    }

    // 2. Generate new UUID
    final newId = _uuid.v4();

    // 3. Save to Secure Storage
    try {
      await _storage.write(key: _storageKey, value: newId);
    } catch (e) {
      debugPrint('⚠️ Error writing to secure storage: $e');
    }

    return newId;
  }
}
