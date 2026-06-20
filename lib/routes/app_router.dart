import 'package:go_router/go_router.dart';

import '../models/user_role.dart';
import '../providers/auth_provider.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/customer/customer_home_screen.dart';
import '../screens/delivery/delivery_home_screen.dart';

class AppRouter {
  AppRouter(this._authProvider);

  final AuthProvider _authProvider;

  GoRouter get router => GoRouter(
        initialLocation: '/splash',
        refreshListenable: _authProvider,
        redirect: (context, state) {
          final location = state.matchedLocation;
          final isAuthRoute = location == '/login' || location == '/register';
          final isLoading = _authProvider.status == AuthStatus.initial ||
              _authProvider.status == AuthStatus.loading;

          if (isLoading) {
            return location == '/splash' ? null : '/splash';
          }

          if (!_authProvider.isAuthenticated) {
            return isAuthRoute ? null : '/login';
          }

          final roleHome = _authProvider.user?.role.homeRoute ?? UserRole.customer.homeRoute;
          if (isAuthRoute || location == '/splash') {
            return roleHome;
          }

          return location == roleHome ? null : roleHome;
        },
        routes: [
          GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
          GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
          GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
          GoRoute(path: '/customer', builder: (context, state) => const CustomerHomeScreen()),
          GoRoute(path: '/admin', builder: (context, state) => const AdminDashboardScreen()),
          GoRoute(path: '/delivery', builder: (context, state) => const DeliveryHomeScreen()),
        ],
      );
}
