package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;

public record TelemetryReadingResult(
		String eventUuid,
		String status,
		String reason,
		Long readingId,
		Instant receivedAt) {
}
