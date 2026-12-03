package za.co.smartcollar.api.telemetry.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record SimulatorRejectedReadingReport(
		@NotBlank @Pattern(regexp = "^[0-9a-fA-F-]{36}$") String eventUuid,
		@NotBlank @Pattern(regexp = "^(BACKEND_REJECTED|INCOMPLETE_RESPONSE|HTTP_CLIENT_ERROR)$")
		String reasonCode) {
}
