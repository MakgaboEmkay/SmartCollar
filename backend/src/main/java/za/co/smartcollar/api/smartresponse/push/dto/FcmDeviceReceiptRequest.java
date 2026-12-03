package za.co.smartcollar.api.smartresponse.push.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

public record FcmDeviceReceiptRequest(
		@NotNull @Positive Long notificationId,
		@NotNull Event event) {

	public enum Event {
		RECEIVED,
		OPENED
	}
}
