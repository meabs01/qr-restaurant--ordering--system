import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/user_role.dart';
import '../providers/auth_provider.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/auth/change_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/auth/verify_email_screen.dart';
import '../screens/customer/customer_shell_screen.dart';
import '../screens/dispatch/dispatch_agent_home_screen.dart';
import '../screens/waiter/waiter_home_screen.dart';

/// Router with role guards per locked-in spec. 4 roles + a verify-email step.
/// A signed-in customer can't reach /admin, /dispatch, or /waiter (even by
/// deep link); each staff role is similarly locked to its own surface.
class AppRouter {
  AppRouter(this._authProvider);

  final AuthProvider _authProvider;

  String _roleHome(UserRole role) {
    switch (role) {
      case UserRole.customer:
        return '/customer';
      case UserRole.admin:
        return '/admin';
      case UserRole.dispatcher:
        return '/dispatch';
      case UserRole.waiter:
        return '/waiter';
    }
  }

  bool _isAuthRoute(String loc) =>
      loc == '/login' ||
      loc == '/register' ||
      loc == '/verify-email';

  GoRouter get router {
    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: _authProvider,
      redirect: (context, state) {
        final location = state.matchedLocation;
        final auth = _authProvider;
        final status = auth.status;

        // Splash holds ONLY while we figure out whether there's a session.
        if (status == AuthStatus.initial || status == AuthStatus.loading) {
          return location == '/splash' ? null : '/splash';
        }

        // Customer signup mid-flow → keep them on /verify-email.
        if (status == AuthStatus.awaitingVerification) {
          return location == '/verify-email' ? null : '/verify-email';
        }

        // Splash is transient — once auth is resolved we must leave it.
        final onSplash = location == '/splash';
        final signedIn = auth.isAuthenticated;

        if (!signedIn) {
          // Unauthenticated: only login/register/verify-email are valid.
          // Splash and anything else yield to /login.
          return (onSplash || !_isAuthRoute(location)) ? '/login' : null;
        }

        final user = auth.user!;
        // Authenticated: bounce away from any auth or splash route.
        if (onSplash || _isAuthRoute(location)) return _roleHome(user.role);

        // Cross-role deep link → bounce to the user's own role home.
        final expectedHome = _roleHome(user.role);
        final rolePrefixes = {
          UserRole.customer: ['/admin', '/dispatch', '/waiter'],
          UserRole.admin: ['/customer', '/dispatch', '/waiter'],
          UserRole.dispatcher: ['/customer', '/admin', '/waiter'],
          UserRole.waiter: ['/customer', '/admin', '/dispatch'],
        };
        for (final p in rolePrefixes[user.role]!) {
          if (location.startsWith(p)) return expectedHome;
        }
        return null;
      },
      routes: [
        GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
        GoRoute(path: '/verify-email', builder: (_, __) => const VerifyEmailScreen()),
        GoRoute(
          path: '/change-password',
          builder: (_, __) => const ChangePasswordScreen(),
        ),
        GoRoute(
          path: '/customer',
          builder: (_, __) => const CustomerShellScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (_, __) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: '/dispatch',
          builder: (_, __) => const DispatchAgentHomeScreen(),
        ),
        GoRoute(
          path: '/waiter',
          builder: (_, __) => const WaiterHomeScreen(),
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        body: Center(child: Text('Route not found: ${state.matchedLocation}')),
      ),
    );
  }
}