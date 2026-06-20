import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/auth_failure.dart';
import '../models/user_role.dart';

class SupabaseAuthService {
  const SupabaseAuthService(this._client);

  final SupabaseClient? _client;

  SupabaseClient get _configuredClient {
    final client = _client;
    if (client == null) {
      throw const AuthFailure(
        'Supabase is not configured. Run with SUPABASE_URL and SUPABASE_ANON_KEY.',
      );
    }
    return client;
  }

  Session? get currentSession => _client?.auth.currentSession;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _configuredClient.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required UserRole role,
  }) {
    return _configuredClient.auth.signUp(
      email: email,
      password: password,
      data: {'role': role.value},
    );
  }

  Future<AuthResponse> recoverSession(String refreshToken) {
    return _configuredClient.auth.setSession(refreshToken);
  }

  Future<void> signOut() {
    return _configuredClient.auth.signOut();
  }
}
