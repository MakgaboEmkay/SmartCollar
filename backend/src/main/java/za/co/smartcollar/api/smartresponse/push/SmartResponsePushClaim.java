package za.co.smartcollar.api.smartresponse.push;

public record SmartResponsePushClaim(
		Long deliveryId,
		Long attemptId,
		Long deviceId,
		FcmPlatform platform,
		String fid,
		FcmPushMessage message) {
}
