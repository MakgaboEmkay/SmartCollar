package za.co.smartcollar.api.herdguardian.ml;

import java.math.BigDecimal;
import java.time.Instant;

public record MlInferenceRequest(Observation observation) {

	public record Observation(
			Long farmId,
			Long animalId,
			Long collarId,
			Long assignmentId,
			String eventUuid,
			Instant measuredAt,
			Instant receivedAt,
			String dataOrigin,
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
			Short schemaVersion) {
	}
}
