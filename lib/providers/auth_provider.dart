import 'package:flutter/foundation.dart';

import '../core/errors/api_failure.dart';
import '../core/errors/auth_failure.dart';
import '../models/app_user.dart';
import '../services/api_client.dart';
import '../services/auth_api.dart';
import '../services/secure_token_storage_service.dart';

/// Auth state for the Melodian app. Handles:
/// - signup → email-code verification → login (customer flow)
/// - login directly (admin / dispatcher / waiter)
/// - session restore (token persists in flutter_secure_storage)
/// - role-based routing flags
enum AuthStatus { initial, loading, awaitingVerification, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this.api, required this.storage, required this.apiClient});

  final AuthApi api;
  final ApiClient apiClient;
  final SecureTokenStorageService storage;

  AuthStatus _status = AuthStatus.initial;
  AppUser? _user;
  String? _errorMessage;

  // During signup, we hold the email until the code is verified.
  String? _pendingVerificationEmail;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  String? get errorMessage => _errorMessage;
  String? get pendingVerificationEmail => _pendingVerificationEmail;
  bool get isAuthenticated =>
      _status == AuthStatus.authenticated && _user != null;

  /// Three-way routing flag (Phase 1+ idea, kept here for parity):
  /// - awaitingVerification: route to /verify-email
  /// - authenticated: route to the role home
  /// - unauthenticated / initial / loading: route to /login or /splash
  /// All other staff (admin / dispatcher / waiter) are never sent to
  /// /verify-email because backend blocks them from creating their own
  /// accounts.
  bool get mustVerifyEmail => _status == AuthStatus.awaitingVerification;

  Future<void> initialize() async {
    _setStatus(AuthStatus.loading);
    try {
      // The Android Keystore (used by flutter_secure_storage under the hood)
      // can stall on its first access on some devices — and a hang here would
      // leave the splash screen forever, since the router keeps redirecting
      // to /splash while status === loading. Hard-cap the read; treat any
      // failure (timeout or exception) as "no saved session".
      String? token;
      try {
        token = await storage
            .readAccessToken()
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        token = null;
      }
      if (token == null) {
        _user = null;
        _setStatus(AuthStatus.unauthenticated);
        return;
      }
      final me = await api.restoreSession();
      if (me != null) {
        _user = me;
        _setStatus(AuthStatus.authenticated);
      } else {
        _user = null;
        _setStatus(AuthStatus.unauthenticated);
      }
    } catch (_) {
      // Last-resort safety net: any unexpected failure still drops us on
      // the login screen rather than freezing the splash.
      _user = null;
      _setStatus(AuthStatus.unauthenticated);
    }
  }

  // ---- Customer signup flow ----

  Future<void> startSignup({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    _setStatus(AuthStatus.loading);
    try {
      final res = await api.register(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
      );
      await storage.saveTokens(
        accessToken: res.accessToken,
        refreshToken: res.refreshToken,
      );
      _user = res.user;
      _pendingVerificationEmail = null;
      _errorMessage = null;
      _setStatus(AuthStatus.authenticated);
    } on ApiFailure catch (err) {
      _user = null;
      _errorMessage = err.message;
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    } catch (err) {
      // Safety net: any unexpected error must still clear the loading state,
      // otherwise the signup button spins forever. ApiClient already
      // normalises network failures to ApiFailure, so this only fires on
      // truly unexpected problems.
      _user = null;
      _errorMessage = 'Something went wrong while creating your account. '
          'Please try again.';
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    }
  }

  Future<void> verifyEmail({required String code}) async {
    final email = _pendingVerificationEmail;
    if (email == null) {
      _errorMessage = 'No pending verification.';
      _setStatus(AuthStatus.unauthenticated);
      return;
    }
    _setStatus(AuthStatus.loading);
    try {
      final res = await api.verifyEmail(email: email, code: code);
      await storage.saveTokens(
        accessToken: res.accessToken,
        refreshToken: res.refreshToken,
      );
      _user = res.user;
      _pendingVerificationEmail = null;
      _errorMessage = null;
      _setStatus(AuthStatus.authenticated);
    } on ApiFailure catch (err) {
      _errorMessage = err.message;
      _setStatus(AuthStatus.awaitingVerification);
      rethrow;
    } catch (err) {
      // Safety net: never leave the UI stuck in loading.
      _errorMessage =
          'Something went wrong while verifying your email. Please try again.';
      _setStatus(AuthStatus.awaitingVerification);
      rethrow;
    }
  }

  Future<void> resendVerificationCode() async {
    final email = _pendingVerificationEmail;
    if (email == null) return;
    await api.resendVerification(email);
  }

  // ---- Change password ----

  /// Admin seeded by `.env` never goes through this — they're treated as
  /// verified and pre-set. This is exposed for the in-app change-password
  /// flow (any signed-in user).
  bool get mustChangePassword => false;

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    _setStatus(AuthStatus.loading);
    try {
      await apiClient.post('/api/auth/change-password', body: {
        'oldPassword': oldPassword,
        'newPassword': newPassword,
      });
      _errorMessage = null;
      _setStatus(AuthStatus.authenticated);
    } on ApiFailure catch (err) {
      _errorMessage = err.message;
      _setStatus(AuthStatus.authenticated);
      rethrow;
    }
  }

  void cancelVerification() {
    _pendingVerificationEmail = null;
    _setStatus(AuthStatus.unauthenticated);
  }

  // ---- Login / logout ----

  Future<void> login({required String email, required String password}) async {
    _setStatus(AuthStatus.loading);
    try {
      final res = await api.login(email: email, password: password);
      await storage.saveTokens(
        accessToken: res.accessToken,
        refreshToken: res.refreshToken,
      );
      _user = res.user;
      _errorMessage = null;
      _setStatus(AuthStatus.authenticated);
    } on ApiFailure catch (err) {
      _user = null;
      _errorMessage = err.message;
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    } on AuthFailure catch (err) {
      _user = null;
      _errorMessage = err.message;
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    } catch (err) {
      // Safety net: never leave the UI stuck in loading.
      _user = null;
      _errorMessage =
          'Something went wrong while signing in. Please try again.';
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    }
  }

  Future<void> logout() async {
    _setStatus(AuthStatus.loading);
    await api.logout();
    await storage.clearTokens();
    _user = null;
    _errorMessage = null;
    _pendingVerificationEmail = null;
    _setStatus(AuthStatus.unauthenticated);
  }

  /// Refreshes the locally-cached user from the backend (used after
  /// availability / status changes by staff).
  Future<void> refreshUser() async {
    try {
      final me = await api.restoreSession();
      if (me != null) {
        _user = me;
        notifyListeners();
      }
    } catch (_) {
      // best-effort; ignore
    }
  }

  /// Update the signed-in user's profile (full name and/or phone). On
  /// success the local user is replaced with the backend's response and
  /// listeners are notified.
  Future<void> updateProfile({String? fullName, String? phone}) async {
    try {
      final updated = await api.updateProfile(fullName: fullName, phone: phone);
      _user = updated;
      _errorMessage = null;
      notifyListeners();
    } on ApiFailure catch (err) {
      _errorMessage = err.message;
      notifyListeners();
      rethrow;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setStatus(AuthStatus s) {
    _status = s;
    notifyListeners();
  }
}