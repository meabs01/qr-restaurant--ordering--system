/// Typed exception thrown by [ApiClient] for any non-2xx response. Carries
/// the HTTP status, the backend's error code (e.g. `invalid_credentials`),
/// a human-readable message, and optional validation details.
class ApiFailure implements Exception {
  const ApiFailure({
    required this.status,
    required this.code,
    required this.message,
    this.details,
  });

  final int status;
  final String code;
  final String message;
  final Object? details;

  @override
  String toString() => 'ApiFailure($code, $status): $message';
}