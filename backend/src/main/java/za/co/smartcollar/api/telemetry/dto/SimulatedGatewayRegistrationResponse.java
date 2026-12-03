package za.co.smartcollar.api.telemetry.dto;

import java.time.Instant;
import java.util.List;

public record SimulatedGatewayRegistrationResponse(
		String gatewayId,
		Long farmId,
		String name,
		String gatewayMode,
		List<Long> collarIds,
		Instant createdAt) {
}
