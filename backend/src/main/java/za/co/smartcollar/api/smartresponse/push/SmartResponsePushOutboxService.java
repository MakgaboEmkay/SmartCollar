package za.co.smartcollar.api.smartresponse.push;

import java.time.Instant;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.entity.SmartResponsePushDelivery;
import za.co.smartcollar.api.repository.FcmDeviceRegistrationRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.repository.SmartResponsePushDeliveryRepository;
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationStatus;

@Service
public class SmartResponsePushOutboxService {

	private final FcmDeviceRegistrationRepository deviceRepository;
	private final SmartResponsePushDeliveryRepository deliveryRepository;
	private final SmartResponseNotificationRepository notificationRepository;
	private final FcmProperties properties;

	public SmartResponsePushOutboxService(
			FcmDeviceRegistrationRepository deviceRepository,
			SmartResponsePushDeliveryRepository deliveryRepository,
			SmartResponseNotificationRepository notificationRepository,
			FcmProperties properties) {
		this.deviceRepository = deviceRepository;
		this.deliveryRepository = deliveryRepository;
		this.notificationRepository = notificationRepository;
		this.properties = properties;
	}

	@Transactional
	public void enqueueForInAppNotification(SmartResponseNotification notification) {
		if (!properties.isEnabled() || notification.getChannel() != SmartResponseChannel.IN_APP) {
			return;
		}
		Instant now = Instant.now();
		List<FcmDeviceRegistration> devices = deviceRepository
				.findAllByUserIdAndActiveTrue(notification.getRecipientUserId());
		enqueue(notification, devices, now);
	}

	@Transactional
	public void enqueuePendingForUser(Long userId) {
		if (!properties.isEnabled()) {
			return;
		}
		List<FcmDeviceRegistration> devices = deviceRepository.findAllByUserIdAndActiveTrue(userId);
		if (devices.isEmpty()) {
			return;
		}
		Instant now = Instant.now();
		notificationRepository.findAllByRecipientUserIdAndChannelAndStatusAndReadAtIsNull(
						userId,
						SmartResponseChannel.IN_APP,
						SmartResponseNotificationStatus.AVAILABLE)
				.forEach(notification -> enqueue(notification, devices, now));
	}

	private void enqueue(
			SmartResponseNotification notification,
			List<FcmDeviceRegistration> devices,
			Instant now) {
		for (FcmDeviceRegistration device : devices) {
			if (!deliveryRepository.existsByNotificationIdAndDeviceId(
					notification.getNotificationId(), device.getDeviceId())) {
				deliveryRepository.save(new SmartResponsePushDelivery(
						notification.getNotificationId(),
						device.getDeviceId(),
						notification.getIdempotencyKey() + ":FCM:" + device.getDeviceId(),
						now));
			}
		}
	}

	@Transactional
	public void cancelQueuedForNotification(Long notificationId) {
		if (!properties.isEnabled()) {
			return;
		}
		deliveryRepository.findAllByNotificationId(notificationId).stream()
				.filter(delivery -> delivery.getStatus() == PushDeliveryStatus.QUEUED)
				.forEach(SmartResponsePushDelivery::markCancelled);
	}

	@Transactional
	public void cancelQueuedForAlert(Long farmId, Long alertId) {
		if (!properties.isEnabled()) {
			return;
		}
		notificationRepository.findAllByAlertIdAndFarmId(alertId, farmId).stream()
				.map(SmartResponseNotification::getNotificationId)
				.forEach(this::cancelQueuedForNotification);
	}
}
