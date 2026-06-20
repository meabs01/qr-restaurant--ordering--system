import 'package:flutter/foundation.dart';

import '../core/errors/auth_failure.dart';
import '../models/app_user.dart';
import '../models/user_role.dart';
import '../repositories/auth_repository.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._authRepository);

  final AuthRepository _authRepository;

  AuthStatus _status = AuthStatus.initial;
  AppUser? _user;
  String? _errorMessage;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _user != null;

  Future<void> initialize() async {
    _setStatus(AuthStatus.loading);
    final restoredUser = await _authRepository.restoreSession();
    _user = restoredUser;
    _errorMessage = null;
    _setStatus(restoredUser == null ? AuthStatus.unauthenticated : AuthStatus.authenticated);
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    await _runAuthAction(() => _authRepository.login(email: email, password: password));
  }

  Future<void> register({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    await _runAuthAction(
      () => _authRepository.register(email: email, password: password, role: role),
    );
  }

  Future<void> logout() async {
    _setStatus(AuthStatus.loading);
    await _authRepository.logout();
    _user = null;
    _errorMessage = null;
    _setStatus(AuthStatus.unauthenticated);
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _runAuthAction(Future<AppUser> Function() action) async {
    _setStatus(AuthStatus.loading);
    try {
      _user = await action();
      _errorMessage = null;
      _setStatus(AuthStatus.authenticated);
    } on AuthFailure catch (error) {
      _user = null;
      _errorMessage = error.message;
      _setStatus(AuthStatus.unauthenticated);
    } catch (_) {
      _user = null;
      _errorMessage = 'Authentication failed. Please try again.';
      _setStatus(AuthStatus.unauthenticated);
    }
  }

  void _setStatus(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}
