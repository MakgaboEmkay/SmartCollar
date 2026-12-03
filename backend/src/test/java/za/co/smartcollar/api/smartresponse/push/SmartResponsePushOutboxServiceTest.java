package za.co.smartcollar.api.smartresponse.push;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.repository.FcmDeviceRegistrationRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.repository.SmartResponsePushDeliveryRepository;
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationStatus;

@ExtendWith(MockitoExtension.class)
class SmartResponsePushOutboxServiceTest {

	@Mock
	private FcmDeviceRegistrationRepository deviceRepository;

	@Mock
	private SmartResponsePushDeliveryRepository deliveryRepository;

	@Mock
	private SmartResponseNotificationRepository notificationRepository;

	@Test
	void doesNotEnqueueTheSameNotificationForADeviceTwice() {
		FcmProperties properties = new FcmProperties();
		properties.setEnabled(true);
		SmartResponsePushOutboxService service = new SmartResponsePushOutboxService(
				deviceRepository, deliveryRepository, notificationRepository, properties);
		SmartResponseNotification notification = new SmartResponseNotification(
				12L,
				3L,
				7L,
				SmartResponseChannel.IN_APP,
				SmartResponseNotificationStatus.AVAILABLE,
				0,
				"12:7:IN_APP:0",
				Instant.now());
		org.springframework.test.util.ReflectionTestUtils.setField(
				notification, "notificationId", 22L);
		FcmDeviceRegistration device = new FcmDeviceRegistration(
				7L, "installation", FcmPlatform.ANDROID, new byte[16], new byte[32], Instant.now());
		org.springframework.test.util.ReflectionTestUtils.setField(device, "deviceId", 33L);
		when(deviceRepository.findAllByUserIdAndActiveTrue(7L)).thenReturn(List.of(device));
		when(deliveryRepository.existsByNotificationIdAndDeviceId(22L, 33L)).thenReturn(true);

		service.enqueueForInAppNotification(notification);

		verify(deliveryRepository, never()).save(any());
	}
}
