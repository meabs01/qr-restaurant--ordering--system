import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureTokenStorageService {
  const SecureTokenStorageService({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  static const _accessTokenKey = 'melodian.access_token';
  static const _refreshTokenKey = 'melodian.refresh_token';

  final FlutterSecureStorage _storage;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<String?> readAccessToken() {
    return _storage.read(key: _accessTokenKey);
  }

  Future<String?> readRefreshToken() {
    return _storage.read(key: _refreshTokenKey);
  }

  Future<void> clearTokens() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  // Remember-me helpers (persisted email + flag so the login form can
  // prefill next time).
  static const _rememberEmailKey = 'melodian.remembered_email';
  static const _rememberFlagKey = 'melodian.remember_flag';

  Future<String?> readRememberedEmail() => _storage.read(key: _rememberEmailKey);
  Future<void> writeRememberedEmail(String email) =>
      _storage.write(key: _rememberEmailKey, value: email);

  Future<bool?> readRememberFlag() =>
      _storage.read(key: _rememberFlagKey).then((v) => v == null ? null : v == '1');
  Future<void> writeRememberFlag(bool keep) =>
      _storage.write(key: _rememberFlagKey, value: keep ? '1' : '0');

  // ---- App-lock settings (persisted in secure storage so they survive a
  // cold start). PIN is stored as a SHA-256 hash, not in plain text.
  static const _appLockEnabledKey = 'melodian.app_lock_enabled';
  static const _appLockPinHashKey = 'melodian.app_lock_pin_hash';
  static const _appLockBiometricKey = 'melodian.app_lock_biometric';
  static const _appLockTimeoutKey = 'melodian.app_lock_timeout_seconds';
  static const _appLockLastBgKey = 'melodian.app_lock_last_background_ms';

  Future<bool> readAppLockEnabled() =>
      _storage.read(key: _appLockEnabledKey).then((v) => v == '1');

  Future<void> writeAppLockEnabled(bool enabled) =>
      _storage.write(key: _appLockEnabledKey, value: enabled ? '1' : '0');

  Future<String?> readPinHash() => _storage.read(key: _appLockPinHashKey);
  Future<void> writePinHash(String hash) =>
      _storage.write(key: _appLockPinHashKey, value: hash);
  Future<void> clearPinHash() => _storage.delete(key: _appLockPinHashKey);

  Future<bool> readBiometricEnabled() =>
      _storage.read(key: _appLockBiometricKey).then((v) => v == '1');
  Future<void> writeBiometricEnabled(bool enabled) =>
      _storage.write(key: _appLockBiometricKey, value: enabled ? '1' : '0');

  /// 0 = immediately on resume; 60 = after 1 minute; 3600 = after 1 hour.
  Future<int> readLockTimeoutSeconds() =>
      _storage.read(key: _appLockTimeoutKey).then((v) {
        if (v == null) return 0;
        return int.tryParse(v) ?? 0;
      });
  Future<void> writeLockTimeoutSeconds(int seconds) =>
      _storage.write(key: _appLockTimeoutKey, value: seconds.toString());

  Future<int?> readLastBackgroundedMs() =>
      _storage.read(key: _appLockLastBgKey).then((v) {
        if (v == null) return null;
        return int.tryParse(v);
      });
  Future<void> writeLastBackgroundedMs(int? ms) async {
    if (ms == null) {
      await _storage.delete(key: _appLockLastBgKey);
    } else {
      await _storage.write(key: _appLockLastBgKey, value: ms.toString());
    }
  }

  /// Wipe every app-lock-related key (used when the user disables the lock
  /// or after a force-logout triggered by repeated PIN failures).
  Future<void> clearAppLockSettings() async {
    await _storage.delete(key: _appLockEnabledKey);
    await _storage.delete(key: _appLockPinHashKey);
    await _storage.delete(key: _appLockBiometricKey);
    await _storage.delete(key: _appLockTimeoutKey);
    await _storage.delete(key: _appLockLastBgKey);
  }
}