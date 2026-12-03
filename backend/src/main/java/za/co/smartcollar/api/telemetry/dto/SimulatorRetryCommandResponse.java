package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;

public record SimulatorRetryCommandResponse(
		String commandId,
		String eventUuid,
		String status,
		Instant requestedAt) {
}
