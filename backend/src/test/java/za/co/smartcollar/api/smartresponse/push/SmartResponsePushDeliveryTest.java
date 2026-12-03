package za.co.smartcollar.api.smartresponse.push;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import org.junit.jupiter.api.Test;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;
import za.co.smartcollar.api.entity.SmartResponsePushDelivery;

class SmartResponsePushDeliveryTest {

	@Test
	void submittedStateDoesNotClaimReceiptUntilClientAcknowledgesIt() {
		Instant now = Instant.parse("2026-12-03T08:00:00Z");
		SmartResponsePushDelivery delivery = new SmartResponsePushDelivery(
				21L, 33L, "notification:21:FCM:33", now);
		delivery.claim(now.plusSeconds(60));

		delivery.markSubmitted("projects/test/messages/42", now.plusSeconds(1));

		assertThat(delivery.getStatus()).isEqualTo(PushDeliveryStatus.SUBMITTED);
		assertThat(delivery.getSubmittedAt()).isEqualTo(now.plusSeconds(1));
		assertThat(delivery.getReceivedAt()).isNull();
		assertThat(delivery.getOpenedAt()).isNull();
	}

	@Test
	void duplicateAndOutOfOrderReceiptsDoNotRegressTheDeliveryState() {
		Instant now = Instant.parse("2026-12-03T08:00:00Z");
		SmartResponsePushDelivery delivery = new SmartResponsePushDelivery(
				21L, 33L, "notification:21:FCM:33", now);
		delivery.claim(now.plusSeconds(60));
		delivery.markUnknown();

		delivery.markOpened(now.plusSeconds(5));
		delivery.markReceived(now.plusSeconds(6));
		delivery.markOpened(now.plusSeconds(7));

		assertThat(delivery.getStatus()).isEqualTo(PushDeliveryStatus.RECEIVED);
		assertThat(delivery.getReceivedAt()).isEqualTo(now.plusSeconds(5));
		assertThat(delivery.getOpenedAt()).isEqualTo(now.plusSeconds(5));
	}

	@Test
	void deactivationPurgesStoredTokenMaterial() {
		FcmDeviceRegistration device = new FcmDeviceRegistration(
				10L,
				"installation-1",
				FcmPlatform.ANDROID,
				new byte[] { 1, 2, 3 },
				new byte[] { 4, 5, 6 },
				Instant.now());

		device.deactivate(Instant.now());

		assertThat(device.isActive()).isFalse();
		assertThat(device.getRegistrationTargetCiphertext()).isNull();
		assertThat(device.getRegistrationTargetHash()).isNull();
	}
}
