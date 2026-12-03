package za.co.smartcollar.api.telemetry.dto;

import java.util.List;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;

public record SimulatedGatewayCreateRequest(
		@NotBlank @Size(max = 120) String name,
		@NotEmpty @Size(max = 100) List<Long> collarIds) {
}
