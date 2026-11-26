abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'SMARTCOLLAR_API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );
}
