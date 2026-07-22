import 'package:flutter_dotenv/flutter_dotenv.dart';

/// HTTP client config. Reads [baseUrl] from the bundled `.env` at runtime via
/// `flutter_dotenv`. A `--dart-define=API_BASE_URL=...` build override still
/// wins if both are present — useful for CI builds that don't commit `.env`.
///
/// `.env` ships inside the APK and must only contain non-secret public values
/// (the backend URL is public by design). Server-side secrets stay on the
/// backend's own environment.
class ApiConfig {
  // CI escape hatch: --dart-define takes precedence over .env.
  static const String _dartDefineOverride =
      String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    final override = _dartDefineOverride;
    if (override.isNotEmpty) return override;
    final fromEnv = dotenv.env['API_BASE_URL'] ?? '';
    return fromEnv;
  }

  static bool get isConfigured => baseUrl.isNotEmpty;
}