import '../models/app_user.dart';
import '../services/api_client.dart';

/// Small wrapper around the auth REST endpoints. Lives on top of ApiClient
/// so the auth_provider doesn't have to know about HTTP shapes.
class AuthApi {
  AuthApi(this._api);
  final ApiClient _api;

  Future<AppUser?> restoreSession() async {
    try {
      final res = await _api.get('/api/auth/me');
      return AppUser.fromJson(Map<String, dynamic>.from(res['user']));
    } catch (_) {
      return null;
    }
  }

  Future<({AppUser user, String accessToken, String refreshToken})> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post('/api/auth/login', body: {
      'email': email,
      'password': password,
    });
    return (
      user: AppUser.fromJson(Map<String, dynamic>.from(res['user'])),
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
    );
  }

  /// Customer signup. Directly registers and returns the authenticated user and session tokens.
  Future<({AppUser user, String accessToken, String refreshToken})> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    final res = await _api.post('/api/auth/register', body: {
      'email': email,
      'password': password,
      'fullName': fullName,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
    });
    return (
      user: AppUser.fromJson(Map<String, dynamic>.from(res['user'])),
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
    );
  }

  Future<({AppUser user, String accessToken, String refreshToken})> verifyEmail({
    required String email,
    required String code,
  }) async {
    final res = await _api.post('/api/auth/verify-email', body: {
      'email': email,
      'code': code,
    });
    return (
      user: AppUser.fromJson(Map<String, dynamic>.from(res['user'])),
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
    );
  }

  Future<({DateTime expiresAt, String? devCode})> resendVerification(String email) async {
    final res = await _api.post('/api/auth/resend-verification', body: {'email': email});
    return (
      expiresAt: DateTime.parse(res['expiresAt'] as String),
      devCode: res['devCode'] as String?,
    );
  }

  Future<void> logout() async {
    try {
      await _api.post('/api/auth/logout');
    } catch (_) {
      // Local cleanup below is the source of truth for the client.
    }
  }

  /// Update the signed-in user's profile (full name and/or phone). Returns
  /// the refreshed user object from the backend.
  Future<AppUser> updateProfile({String? fullName, String? phone}) async {
    final res = await _api.patch('/api/auth/me', body: {
      if (fullName != null) 'fullName': fullName,
      if (phone != null) 'phone': phone,
    });
    return AppUser.fromJson(Map<String, dynamic>.from(res['user']));
  }

  /// Step 1 of forgot-password: request a reset OTP via email. Returns the
  /// dev code in mock mode (no SMTP) so the app can complete the flow.
  Future<String?> requestPasswordReset(String email) async {
    final res = await _api.post('/api/auth/forgot-password', body: {'email': email});
    return res['devCode'] as String?;
  }

  /// Step 2 of forgot-password: verify the OTP and set the new password.
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _api.post('/api/auth/reset-password', body: {
      'email': email,
      'code': code,
      'newPassword': newPassword,
    });
  }
}