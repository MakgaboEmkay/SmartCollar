package za.co.smartcollar.api.smartresponse;

public record SmartResponseDispatchClaim(
		Long notificationId,
		Long attemptId,
		SmartResponseDelivery delivery) {
}
