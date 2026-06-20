import 'user_role.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    this.accessToken,
  });

  final String id;
  final String email;
  final UserRole role;
  final String? accessToken;
}
