import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

import 'secure_token_storage_service.dart';

/// Lock timeout presets surfaced in the Account page.
enum AppLockTimeout {
  immediately(0, 'Immediately'),
  oneMinute(60, 'After 60 seconds'),
  oneHour(3600, 'After 1 hour');

  const AppLockTimeout(this.seconds, this.label);
  final int seconds;
  final String label;

  static AppLockTimeout fromSeconds(int s) {
    for (final t in AppLockTimeout.values) {
      if (t.seconds == s) return t;
    }
    return AppLockTimeout.immediately;
  }
}

/// Owns app-lock state: is the app currently locked? are the settings on?
/// what was the last-background timestamp? Listens to lifecycle events so
/// a freshly resumed app is locked when the timeout has elapsed.
///
/// Biometrics use [LocalAuthentication] from `package:local_auth`. The PIN
/// is stored as a SHA-256 hash; verification just re-hashes and compares.
class AppLockService extends ChangeNotifier {
  AppLockService(this._storage);

  final SecureTokenStorageService _storage;
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _loaded = false;
  bool _enabled = false;
  bool _biometricEnabled = false;
  int _timeoutSeconds = 0;
  String? _pinHash;
  int? _lastBackgroundedMs;
  bool _isLocked = false;
  bool _biometricsAvailable = false;

  bool get loaded => _loaded;
  bool get enabled => _enabled;
  bool get biometricEnabled => _biometricEnabled;
  AppLockTimeout get timeout => AppLockTimeout.fromSeconds(_timeoutSeconds);
  int get timeoutSeconds => _timeoutSeconds;
  String? get pinHash => _pinHash;
  bool get isLocked => _isLocked;
  bool get biometricsAvailable => _biometricsAvailable;

  /// Length of PIN required (classic 4-digit).
  static const int pinLength = 4;

  /// Max wrong PIN attempts before the app force-logs-out the user.
  static const int maxFailedAttempts = 5;

  /// One-shot load of persisted settings — call once at app start (after
  /// auth provider initialises) and on Account-screen reopen.
  Future<void> load() async {
    _enabled = await _storage.readAppLockEnabled();
    _biometricEnabled = await _storage.readBiometricEnabled();
    _timeoutSeconds = await _storage.readLockTimeoutSeconds();
    _pinHash = await _storage.readPinHash();
    _lastBackgroundedMs = await _storage.readLastBackgroundedMs();
    try {
      // Prefer a true "can the user enroll biometrics right now" check;
      // fall back to "is the hardware capable" on devices that don't
      // distinguish well.
      final canCheck = await _localAuth.canCheckBiometrics;
      final supported = await _localAuth.isDeviceSupported();
      _biometricsAvailable = canCheck || supported;
    } catch (_) {
      _biometricsAvailable = false;
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    // Never persist an enabled lock without a recovery method. The Account UI
    // creates the PIN first, but this service-level guard also protects any
    // future caller from creating an unrecoverable locked state.
    if (value && _pinHash == null) {
      _enabled = false;
      await _storage.writeAppLockEnabled(false);
      notifyListeners();
      return;
    }

    _enabled = value;
    await _storage.writeAppLockEnabled(value);
    if (!value) {
      // Disable → wipe PIN + biometric flag + background stamp so a
      // later re-enable starts fresh.
      _pinHash = null;
      _biometricEnabled = false;
      await _storage.clearPinHash();
      await _storage.writeBiometricEnabled(false);
      await _storage.writeLastBackgroundedMs(null);
    }
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool value) async {
    _biometricEnabled = value;
    await _storage.writeBiometricEnabled(value);
    notifyListeners();
  }

  Future<void> setTimeout(AppLockTimeout value) async {
    _timeoutSeconds = value.seconds;
    await _storage.writeLockTimeoutSeconds(value.seconds);
    notifyListeners();
  }

  /// Persists a new PIN. Caller is responsible for validating that both
  /// entries match and meet length requirements.
  Future<void> setPin(String pin) async {
    _pinHash = hashPin(pin);
    await _storage.writePinHash(_pinHash!);
    notifyListeners();
  }

  bool verifyPin(String pin) {
    if (_pinHash == null) return false;
    return hashPin(pin) == _pinHash;
  }

  /// SHA-256 of the PIN, salted with a per-app constant so a leaked
  /// device-stored hash from a different app doesn't help an attacker.
  static String hashPin(String pin) {
    final bytes = utf8.encode('melodian.app_lock::$pin');
    return sha256.convert(bytes).toString();
  }

  // ---- Lifecycle hooks -------------------------------------------------

  /// Called from `WidgetsBindingObserver.didChangeAppLifecycleState` when
  /// the app loses foreground. We just stamp the time so [evaluateOnResume]
  /// can decide whether to lock.
  Future<void> recordBackground() async {
    _lastBackgroundedMs = DateTime.now().millisecondsSinceEpoch;
    await _storage.writeLastBackgroundedMs(_lastBackgroundedMs);
  }

  /// Called on resume. Locks the app if the configured timeout has elapsed
  /// since the last background stamp. With timeout=0 this always locks.
  Future<void> evaluateOnResume() async {
    if (!_enabled) return;
    if (_timeoutSeconds == 0) {
      _lock();
      return;
    }
    final last = _lastBackgroundedMs;
    if (last == null) {
      _lock(); // never recorded → assume we're stale
      return;
    }
    final elapsedMs = DateTime.now().millisecondsSinceEpoch - last;
    if (elapsedMs >= _timeoutSeconds * 1000) {
      _lock();
    }
  }

  void _lock() {
    if (_isLocked) return;
    // A lock without a set PIN is unrecoverable — the user could never unlock.
    // Guard against it so a half-configured lock can never trap them out.
    if (_pinHash == null) return;
    _isLocked = true;
    notifyListeners();
  }

  void unlock() {
    if (!_isLocked) return;
    _isLocked = false;
    notifyListeners();
  }

  // ---- Biometrics -------------------------------------------------------

  /// Tries the device's enrolled biometrics (fingerprint / face). Returns
  /// true on success. Errors are swallowed — caller shows a toast.
  Future<bool> authenticateWithBiometrics() async {
    if (!_biometricsAvailable || !_biometricEnabled) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock Melodian',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  /// Wipes every lock-related setting — used on force-logout.
  Future<void> wipeSettings() async {
    _enabled = false;
    _biometricEnabled = false;
    _timeoutSeconds = 0;
    _pinHash = null;
    _lastBackgroundedMs = null;
    _isLocked = false;
    await _storage.clearAppLockSettings();
    notifyListeners();
  }
}