package za.co.smartcollar.api.telemetry.dto;

import java.math.BigDecimal;
import java.time.Instant;

public record TelemetryReadingResponse(
		String eventUuid,
		Instant measuredAt,
		Instant receivedAt,
		TelemetryAnimalAssignmentResponse animalAssignment,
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
		String dataOrigin,
		short schemaVersion) {
}
