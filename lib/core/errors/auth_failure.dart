/// Auth-specific failure. Currently a thin alias for [ApiFailure] so callers
/// can `on AuthFailure catch` if they want a single error type across the
/// auth surface; keep it as its own class so future client-side checks
/// (e.g. "session expired") can be added without touching every call site.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => 'AuthFailure($code): $message';
}