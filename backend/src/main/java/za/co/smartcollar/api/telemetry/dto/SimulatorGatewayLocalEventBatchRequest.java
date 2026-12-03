package za.co.smartcollar.api.telemetry.dto;

import java.util.List;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record SimulatorGatewayLocalEventBatchRequest(
		@NotBlank @Pattern(regexp = "^[0-9a-fA-F-]{36}$") String gatewayId,
		@NotEmpty @Size(max = 100) List<@Valid SimulatorGatewayLocalEventRequest> events) {
}
