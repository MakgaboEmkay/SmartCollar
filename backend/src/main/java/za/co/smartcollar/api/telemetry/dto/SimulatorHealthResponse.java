package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;

public record SimulatorHealthResponse(
		Long collarId,
		Long farmId,
		String gatewayMode,
		Instant lastReportedAt,
		int queuedTelemetryCount,
		int rejectedTelemetryCount) {
}
