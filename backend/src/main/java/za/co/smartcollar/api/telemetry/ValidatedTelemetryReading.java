package za.co.smartcollar.api.telemetry;

import java.math.BigDecimal;
import java.time.Instant;

record ValidatedTelemetryReading(
		String eventUuid,
		Instant measuredAt,
		BigDecimal gpsLatitude,
		BigDecimal gpsLongitude,
		String gpsFixStatus,
		BigDecimal activityPercent,
		String movementState,
		BigDecimal temperatureC,
		BigDecimal batteryPercent,
		String batteryCondition,
		String loraCommunicationStatus,
		Short loraRssiDbm,
		String esp32Status,
		short schemaVersion) {
}
