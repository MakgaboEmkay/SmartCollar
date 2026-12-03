package za.co.smartcollar.api.smartresponse.push.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;

public record FcmDeviceRegistrationResponse(
		Long deviceId,
		String platform,
		boolean active,
		Instant lastSeenAt) {

	public static FcmDeviceRegistrationResponse from(FcmDeviceRegistration device) {
		return new FcmDeviceRegistrationResponse(
				device.getDeviceId(),
				device.getPlatform().name(),
				device.isActive(),
				device.getLastSeenAt());
	}
}
