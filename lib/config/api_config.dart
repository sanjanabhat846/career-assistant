/// Backend API configuration for Career Assistant.
///
/// Contains only the backend service base URL (never external AI API keys).
class ApiConfig {
  ApiConfig._();

  /// Base URL of the FastAPI analyzer backend.
  ///
  /// Override at build/run time via `--dart-define=ANALYZER_API_URL=...`.
  static const String analyzerBaseUrl = String.fromEnvironment(
    'ANALYZER_API_URL',
    defaultValue: 'http://localhost:8000',
  );
}
