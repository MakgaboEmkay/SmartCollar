package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;
import java.util.List;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record SimulatorHealthRequest(
		@NotNull @Min(0) @Max(1_000_000) Integer queuedTelemetryCount,
		@NotNull @Min(0) @Max(1_000_000) Integer rejectedTelemetryCount,
		Instant oldestPendingAt,
		Instant lastSuccessfulSyncAt,
		@Pattern(regexp = "^[0-9a-fA-F-]{36}$") String gatewayId,
		@Min(0) @Max(1_000_000) Integer localEventCount,
		@Min(0) @Max(1_000_000) Integer synchronizationFailureCount,
		@Size(max = 1000) List<@jakarta.validation.Valid SimulatorRejectedReadingReport> rejectedReadings,
		Boolean rejectedReadingsComplete,
		@Size(max = 1000) List<@Pattern(regexp = "^[0-9a-fA-F-]{36}$") String> appliedRetryCommandIds) {
}
