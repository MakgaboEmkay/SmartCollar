package za.co.smartcollar.api.telemetry.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

public record SimulatorHealthRequest(
		@NotNull @Min(0) @Max(1_000_000) Integer queuedTelemetryCount,
		@NotNull @Min(0) @Max(1_000_000) Integer rejectedTelemetryCount) {
}
