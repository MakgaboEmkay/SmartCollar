package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;

public record SimulatorRejectedReadingResponse(
		Long collarId,
		String eventUuid,
		String reasonCode,
		String status,
		Instant lastReportedAt) {
}
