package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;
import java.util.List;

public record SimulatorHealthResponse(
		Long collarId,
		Long farmId,
		String gatewayMode,
		String gatewayType,
		Instant lastReportedAt,
		int queuedTelemetryCount,
		int rejectedTelemetryCount,
		Instant oldestPendingAt,
		Instant lastSuccessfulSyncAt,
		String gatewayId,
		String gatewayName,
		String connectivityState,
		int connectedCollarCount,
		int gatewayPendingTelemetryCount,
		int gatewayRejectedTelemetryCount,
		Instant gatewayOldestPendingAt,
		Instant gatewayLastSuccessfulSyncAt,
		int gatewayLocalEventCount,
		int synchronizationFailureCount,
		boolean canRetryRejectedReadings,
		List<SimulatorRejectedReadingResponse> rejectedReadings,
		List<SimulatorRetryCommandResponse> pendingRetryCommands) {
}
