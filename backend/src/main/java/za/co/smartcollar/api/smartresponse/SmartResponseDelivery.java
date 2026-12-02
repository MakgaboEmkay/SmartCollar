package za.co.smartcollar.api.smartresponse;

public record SmartResponseDelivery(
		SmartResponseChannel channel,
		String destination,
		Long farmId,
		Long alertId,
		String severity,
		String category,
		String idempotencyKey) {
}
