package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;

public record TelemetryAnimalAssignmentResponse(
		Long assignmentId,
		Long animalId,
		Instant startedAt,
		Instant endedAt) {
}
