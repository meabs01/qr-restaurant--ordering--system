/// HTTP client config. Values are passed in at build time via
/// `--dart-define`. Required at app startup; missing values throw on init.
class ApiConfig {
  static const String baseUrl = String.fromEnvironment('API_BASE_URL');

  static bool get isConfigured => baseUrl.isNotEmpty;
}