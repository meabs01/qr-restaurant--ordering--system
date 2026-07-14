import '../core/errors/api_failure.dart';
import '../core/errors/auth_failure.dart';
import '../models/app_user.dart';
import '../models/user_role.dart';
import '../services/api_client.dart';
import '../services/secure_token_storage_service.dart';
import 'contracts.dart';

/// Auth repository backed by the Render backend (no Supabase client). The
/// backend is authoritative for signup, login, refresh, password change,
/// and `me` — including the `mustChangePassword` flag used by the forced
/// password change flow (build plan §4).
class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository({
    required ApiClient apiClient,
    required SecureTokenStorageService tokenStorage,
  })  : _api = apiClient,
        _storage = tokenStorage;

  final ApiClient _api;
  final SecureTokenStorageService _storage;

  static AppUser _userFromJson(Map<String, dynamic> json) {
    return AppUser.fromJson({
      'id': json['id'],
      'email': json['email'],
      'role': json['role'],
      'full_name': json['fullName'],
      'phone': json['phone'],
      'must_change_password': json['mustChangePassword'] ?? false,
    });
  }

  static AuthFailure _toAuthFailure(Object e) {
    if (e is ApiFailure) {
      return AuthFailure(e.message, code: e.code);
    }
    return AuthFailure('Authentication failed. Please try again.');
  }

  @override
  Future<AppUser?> restoreSession() async {
    final accessToken = await _storage.readAccessToken();
    if (accessToken == null || accessToken.isEmpty) return null;
    try {
      final res = await _api.get('/api/auth/me');
      final user = _userFromJson(Map<String, dynamic>.from(res['user']));
      return user;
    } on ApiFailure catch (err) {
      if (err.status == 401) {
        // Token rejected — clear and let the user sign in again.
        await _storage.clearTokens();
        return null;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AppUser> login({required String email, required String password}) async {
    try {
      final res = await _api.post('/api/auth/login', body: {
        'email': email,
        'password': password,
      });
      await _persistTokens(res);
      return _userFromJson(Map<String, dynamic>.from(res['user']));
    } on ApiFailure catch (e) {
      throw _toAuthFailure(e);
    }
  }

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required UserRole role,
    required String fullName,
    String? phone,
  }) async {
    try {
      final res = await _api.post('/api/auth/register', body: {
        'email': email,
        'password': password,
        'fullName': fullName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'role': role.value,
      });
      await _persistTokens(res);
      return _userFromJson(Map<String, dynamic>.from(res['user']));
    } on ApiFailure catch (e) {
      throw _toAuthFailure(e);
    }
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      await _api.post('/api/auth/change-password', body: {
        'oldPassword': oldPassword,
        'newPassword': newPassword,
      });
    } on ApiFailure catch (e) {
      throw _toAuthFailure(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _api.post('/api/auth/logout');
    } on ApiFailure catch (_) {
      // Ignore — local cleanup below is the source of truth for the client.
    } finally {
      await _storage.clearTokens();
    }
  }

  Future<void> _persistTokens(Map<String, dynamic> authResponse) async {
    final accessToken = authResponse['accessToken'] as String?;
    final refreshToken = authResponse['refreshToken'] as String?;
    if (accessToken == null) return;
    await _storage.saveTokens(
      accessToken: accessToken,
      refreshToken: refreshToken ?? '',
    );
  }
}