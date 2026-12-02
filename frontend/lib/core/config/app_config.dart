abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'SMARTCOLLAR_API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  static const telemetryStaleAfterMinutes = int.fromEnvironment(
    'SMARTCOLLAR_TELEMETRY_STALE_AFTER_MINUTES',
    defaultValue: 15,
  );
  static const telemetryStaleAfter = Duration(
    minutes: telemetryStaleAfterMinutes,
  );

  static const monitoringRefreshIntervalSeconds = int.fromEnvironment(
    'SMARTCOLLAR_MONITORING_REFRESH_INTERVAL_SECONDS',
    defaultValue: 30,
  );
  static const monitoringRefreshInterval = Duration(
    seconds: monitoringRefreshIntervalSeconds,
  );

  static const simulatorGatewayStatusStaleAfterMinutes = int.fromEnvironment(
    'SMARTCOLLAR_SIMULATOR_STATUS_STALE_AFTER_MINUTES',
    defaultValue: 2,
  );
  static const simulatorGatewayStatusStaleAfter = Duration(
    minutes: simulatorGatewayStatusStaleAfterMinutes,
  );
}
