package za.co.smartcollar.api.telemetry.dto;

import java.math.BigDecimal;

public record TelemetryReadingRequest(
		String eventUuid,
		String measuredAt,
		BigDecimal gpsLatitude,
		BigDecimal gpsLongitude,
		String gpsFixStatus,
		BigDecimal activityPercent,
		String movementState,
		BigDecimal temperatureC,
		BigDecimal batteryPercent,
		String batteryCondition,
		String loraCommunicationStatus,
		Integer loraRssiDbm,
		String esp32Status,
		Integer schemaVersion) {
}
