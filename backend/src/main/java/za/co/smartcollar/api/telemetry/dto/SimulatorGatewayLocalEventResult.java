package za.co.smartcollar.api.telemetry.dto;

public record SimulatorGatewayLocalEventResult(
		String eventUuid,
		String status,
		String source,
		String classification) {
}
