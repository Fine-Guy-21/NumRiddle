import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

class AuthLocalDataSource {
  AuthLocalDataSource([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'numriddle.auth.session.v1';
  static const _accountSessionKey = 'numriddle.auth.account_session.v1';
  static const _clientDeviceIdKey = 'numriddle.auth.device.v1';

  // Legacy keys — read once during migration, then deleted.
  static const _legacyAccessKey = 'numriddle.auth.access.v1';
  static const _legacyRefreshKey = 'numriddle.auth.refresh.v1';
  static const _legacyAccessExpiryKey = 'numriddle.auth.access_expiry.v1';
  static const _legacyUserKey = 'numriddle.auth.user.v1';
  static const _legacyServerDeviceKey = 'numriddle.auth.server_device.v1';

  final FlutterSecureStorage _storage;

  Future<String?> readRawSession() async {
    final raw = await _storage.read(key: _sessionKey);
    if (raw != null) return raw;
    return _migrateFromLegacy();
  }

  Future<String?> _migrateFromLegacy() async {
    final access = await _storage.read(key: _legacyAccessKey);
    final refresh = await _storage.read(key: _legacyRefreshKey);
    final accessExpiry = await _storage.read(key: _legacyAccessExpiryKey);
    final userId = await _storage.read(key: _legacyUserKey);
    final serverDeviceId = await _storage.read(key: _legacyServerDeviceKey);

    if (access == null ||
        refresh == null ||
        accessExpiry == null ||
        userId == null ||
        serverDeviceId == null) {
      return null;
    }

    final raw = jsonEncode({
      'userId': userId,
      'deviceId': serverDeviceId,
      'accessToken': access,
      'refreshToken': refresh,
      'accessExpiresAt': accessExpiry,
    });
    await _storage.write(key: _sessionKey, value: raw);

    await _storage.delete(key: _legacyAccessKey);
    await _storage.delete(key: _legacyRefreshKey);
    await _storage.delete(key: _legacyAccessExpiryKey);
    await _storage.delete(key: _legacyUserKey);
    await _storage.delete(key: _legacyServerDeviceKey);
    return raw;
  }

  Future<void> writeRawSession(String raw) =>
      _storage.write(key: _sessionKey, value: raw);

  Future<void> deleteRawSession() => _storage.delete(key: _sessionKey);

  Future<bool> isAccountSession() async =>
      (await _storage.read(key: _accountSessionKey)) == 'true';

  Future<String?> readAccountSession() =>
      _storage.read(key: _accountSessionKey);

  Future<void> setAccountSession(bool isAccount) => _storage.write(
    key: _accountSessionKey,
    value: isAccount ? 'true' : 'false',
  );

  Future<void> writeAccountSessionRaw(String value) =>
      _storage.write(key: _accountSessionKey, value: value);

  Future<void> deleteAccountSession() =>
      _storage.delete(key: _accountSessionKey);

  Future<void> markAsAccount() =>
      _storage.write(key: _accountSessionKey, value: 'true');

  Future<String> ensureClientDeviceId() async {
    final existing = await _storage.read(key: _clientDeviceIdKey);
    if (existing != null) return existing;
    final id = const Uuid().v4();
    await _storage.write(key: _clientDeviceIdKey, value: id);
    return id;
  }

  Future<void> clearAll() async {
    await _storage.delete(key: _sessionKey);
    await _storage.delete(key: _accountSessionKey);
    await _storage.delete(key: _clientDeviceIdKey);
    await _storage.delete(key: _legacyAccessKey);
    await _storage.delete(key: _legacyRefreshKey);
    await _storage.delete(key: _legacyAccessExpiryKey);
    await _storage.delete(key: _legacyUserKey);
    await _storage.delete(key: _legacyServerDeviceKey);
  }
}
