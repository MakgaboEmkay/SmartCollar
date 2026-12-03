package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

public record SimulatorGatewayLocalEventRequest(
		@NotBlank @Pattern(regexp = "^[0-9a-fA-F-]{36}$") String eventUuid,
		@NotNull Instant occurredAt,
		@NotBlank @Pattern(regexp = "^SIMULATOR_TEST_ONLY$") String eventType) {
}
