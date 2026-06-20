import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/auth_failure.dart';
import '../models/app_user.dart';
import '../models/user_role.dart';
import '../services/secure_token_storage_service.dart';
import '../services/supabase_auth_service.dart';

abstract class AuthRepository {
  Future<AppUser?> restoreSession();

  Future<AppUser> login({
    required String email,
    required String password,
  });

  Future<AppUser> register({
    required String email,
    required String password,
    required UserRole role,
  });

  Future<void> logout();
}

class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository({
    required SupabaseAuthService authService,
    required SecureTokenStorageService tokenStorage,
  })  : _authService = authService,
        _tokenStorage = tokenStorage;

  final SupabaseAuthService _authService;
  final SecureTokenStorageService _tokenStorage;

  @override
  Future<AppUser?> restoreSession() async {
    try {
      final currentSession = _authService.currentSession;
      if (currentSession != null) {
        return _mapSession(currentSession);
      }

      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken == null) {
        return null;
      }

      final response = await _authService.recoverSession(refreshToken);
      return _mapResponse(response);
    } on AuthFailure {
      return null;
    } on AuthException {
      await _tokenStorage.clearTokens();
      return null;
    }
  }

  @override
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _authService.signIn(email: email, password: password);
      return _mapResponse(response);
    } on AuthException catch (error) {
      throw AuthFailure(error.message);
    }
  }

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    try {
      final response = await _authService.signUp(
        email: email,
        password: password,
        role: role,
      );
      return _mapResponse(response, fallbackRole: role);
    } on AuthException catch (error) {
      throw AuthFailure(error.message);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _authService.signOut();
    } on AuthFailure {
      // Local cleanup still matters if Supabase is unavailable.
    } finally {
      await _tokenStorage.clearTokens();
    }
  }

  Future<AppUser> _mapResponse(
    AuthResponse response, {
    UserRole? fallbackRole,
  }) async {
    final session = response.session;
    final user = response.user ?? session?.user;
    if (user == null) {
      throw const AuthFailure('Authentication did not return a user.');
    }

    final refreshToken = session?.refreshToken;
    if (session != null && refreshToken != null) {
      await _tokenStorage.saveTokens(
        accessToken: session.accessToken,
        refreshToken: refreshToken,
      );
    }

    return _mapUser(user, session, fallbackRole: fallbackRole);
  }

  AppUser _mapSession(Session session) {
    return _mapUser(session.user, session);
  }

  AppUser _mapUser(User user, Session? session, {UserRole? fallbackRole}) {
    final metadata = user.userMetadata ?? <String, dynamic>{};
    final metadataRole = metadata['role'] as String?;
    final role = metadataRole == null && fallbackRole != null
        ? fallbackRole
        : UserRole.fromString(metadataRole);

    return AppUser(
      id: user.id,
      email: user.email ?? '',
      role: role,
      accessToken: session?.accessToken,
    );
  }
}
