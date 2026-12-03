package za.co.smartcollar.api.telemetry.dto;

import java.util.List;

public record SimulatorGatewayLocalEventBatchResponse(
		int acceptedCount,
		int duplicateCount,
		int rejectedCount,
		List<SimulatorGatewayLocalEventResult> results) {
}
