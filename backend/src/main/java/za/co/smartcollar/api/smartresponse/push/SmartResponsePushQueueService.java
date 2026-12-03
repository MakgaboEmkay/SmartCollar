package za.co.smartcollar.api.smartresponse.push;

import jakarta.persistence.EntityManager;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.entity.SmartResponsePushAttempt;
import za.co.smartcollar.api.entity.SmartResponsePushDelivery;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FcmDeviceRegistrationRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.repository.SmartResponsePushAttemptRepository;
import za.co.smartcollar.api.repository.SmartResponsePushDeliveryRepository;
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.service.exception.ResourceConflictException;

@Service
public class SmartResponsePushQueueService {

	private static final int BATCH_SIZE = 100;
	private static final Duration PROVIDER_UNAVAILABLE_DELAY = Duration.ofMinutes(5);

	private final SmartResponsePushDeliveryRepository deliveryRepository;
	private final SmartResponsePushAttemptRepository attemptRepository;
	private final SmartResponseNotificationRepository notificationRepository;
	private final FcmDeviceRegistrationRepository deviceRepository;
	private final HerdGuardianAlertRepository alertRepository;
	private final FarmMemberRepository farmMemberRepository;
	private final FcmRegistrationTargetCipher registrationTargetCipher;
	private final FcmProperties properties;
	private final SmartResponsePushOutboxService pushOutboxService;
	private final EntityManager entityManager;

	public SmartResponsePushQueueService(
			SmartResponsePushDeliveryRepository deliveryRepository,
			SmartResponsePushAttemptRepository attemptRepository,
			SmartResponseNotificationRepository notificationRepository,
			FcmDeviceRegistrationRepository deviceRepository,
			HerdGuardianAlertRepository alertRepository,
			FarmMemberRepository farmMemberRepository,
			FcmRegistrationTargetCipher registrationTargetCipher,
			FcmProperties properties,
			SmartResponsePushOutboxService pushOutboxService,
			EntityManager entityManager) {
		this.deliveryRepository = deliveryRepository;
		this.attemptRepository = attemptRepository;
		this.notificationRepository = notificationRepository;
		this.deviceRepository = deviceRepository;
		this.alertRepository = alertRepository;
		this.farmMemberRepository = farmMemberRepository;
		this.registrationTargetCipher = registrationTargetCipher;
		this.properties = properties;
		this.pushOutboxService = pushOutboxService;
		this.entityManager = entityManager;
	}

	@Transactional(readOnly = true)
	public List<Long> dueDeliveryIds(Instant now) {
		return deliveryRepository.findDueIds(
				PushDeliveryStatus.QUEUED, now, PageRequest.of(0, BATCH_SIZE));
	}

	@Transactional
	public Optional<SmartResponsePushClaim> claim(Long deliveryId, Instant now) {
		SmartResponsePushDelivery snapshot = deliveryRepository.findById(deliveryId).orElse(null);
		if (snapshot == null
				|| snapshot.getStatus() != PushDeliveryStatus.QUEUED
				|| snapshot.getNextAttemptAt().isAfter(now)) {
			return Optional.empty();
		}
		SmartResponseNotification notification = notificationRepository
				.findByIdForUpdate(snapshot.getNotificationId()).orElse(null);
		if (notification == null
				|| notification.getChannel() != SmartResponseChannel.IN_APP
				|| notification.getReadAt() != null) {
			deliveryRepository.findByIdForUpdate(deliveryId)
					.filter(delivery -> delivery.getStatus() == PushDeliveryStatus.QUEUED)
					.ifPresent(SmartResponsePushDelivery::markCancelled);
			return Optional.empty();
		}
		HerdGuardianAlert alert = alertRepository
				.findByAlertIdAndFarmIdForUpdate(notification.getAlertId(), notification.getFarmId())
				.orElse(null);
		if (alert == null || !"ACTIVE".equals(alert.getState())) {
			deliveryRepository.findByIdForUpdate(deliveryId)
					.filter(delivery -> delivery.getStatus() == PushDeliveryStatus.QUEUED)
					.ifPresent(SmartResponsePushDelivery::markCancelled);
			return Optional.empty();
		}
		SmartResponsePushDelivery delivery = deliveryRepository.findByIdForUpdate(deliveryId).orElse(null);
		if (delivery == null
				|| delivery.getStatus() != PushDeliveryStatus.QUEUED
				|| delivery.getNextAttemptAt().isAfter(now)) {
			return Optional.empty();
		}
		FarmMember member = farmMemberRepository
				.findById_FarmIdAndId_UserId(notification.getFarmId(), notification.getRecipientUserId())
				.orElse(null);
		if (member == null) {
			delivery.markCancelled();
			return Optional.empty();
		}
		FcmDeviceRegistration device = deviceRepository.findByIdForUpdate(delivery.getDeviceId())
				.orElse(null);
		if (device == null || !device.isActive()
				|| !device.getUserId().equals(notification.getRecipientUserId())) {
			delivery.markCancelled();
			return Optional.empty();
		}
		if (delivery.getAttemptCount() >= properties.getMaximumAttempts()) {
			delivery.markFailed();
			return Optional.empty();
		}

		delivery.claim(now.plus(properties.getAttemptLease()));
		SmartResponsePushAttempt attempt = attemptRepository.saveAndFlush(
				new SmartResponsePushAttempt(
						deliveryId, delivery.getAttemptCount(), now));
		deliveryRepository.saveAndFlush(delivery);
		return Optional.of(new SmartResponsePushClaim(
				deliveryId,
				attempt.getPushAttemptId(),
				device.getDeviceId(),
				device.getPlatform(),
				registrationTargetCipher.decrypt(device.getRegistrationTargetCiphertext()),
				new FcmPushMessage(
						notification.getNotificationId(),
						notification.getFarmId(),
						notification.getAlertId())));
	}

	@Transactional
	public void deferForUnavailableProvider(Long deliveryId, Instant now) {
		deliveryRepository.findByIdForUpdate(deliveryId)
				.filter(delivery -> delivery.getStatus() == PushDeliveryStatus.QUEUED
						&& !delivery.getNextAttemptAt().isAfter(now))
				.ifPresent(delivery -> delivery.deferUntil(now.plus(PROVIDER_UNAVAILABLE_DELAY)));
	}

	@Transactional
	public void complete(Long deliveryId, Long attemptId, FcmPushResult result, Instant now) {
		SmartResponsePushDelivery delivery = deliveryRepository.findByIdForUpdate(deliveryId)
				.orElseThrow(() -> new IllegalStateException("Push delivery disappeared during dispatch"));
		SmartResponsePushAttempt attempt = attemptRepository
				.findByPushAttemptIdAndPushDeliveryId(attemptId, deliveryId)
				.orElseThrow(() -> new IllegalStateException("Push attempt disappeared during dispatch"));
		switch (result.outcome()) {
			case ACCEPTED -> {
				attempt.complete(
						PushAttemptOutcome.SUBMITTED,
						result.resultCode(),
						result.providerMessageId(),
						now);
				delivery.markSubmitted(result.providerMessageId(), now);
			}
			case RETRYABLE_FAILURE -> {
				attempt.complete(PushAttemptOutcome.RETRYABLE_FAILURE, result.resultCode(), null, now);
				if (delivery.getStatus() == PushDeliveryStatus.RECEIVED) {
					break;
				}
				if (delivery.getAttemptCount() >= properties.getMaximumAttempts()) {
					delivery.markFailed();
				} else {
					delivery.deferUntil(now.plus(retryDelay(delivery.getAttemptCount())));
				}
			}
			case PERMANENT_FAILURE -> {
				attempt.complete(PushAttemptOutcome.FINAL_FAILURE, result.resultCode(), null, now);
				if (delivery.getStatus() != PushDeliveryStatus.RECEIVED) {
					delivery.markFailed();
				}
			}
			case UNKNOWN -> {
				attempt.complete(PushAttemptOutcome.UNKNOWN, result.resultCode(), null, now);
				if (delivery.getStatus() != PushDeliveryStatus.RECEIVED) {
					delivery.markUnknown();
				}
			}
		}
		deliveryRepository.saveAndFlush(delivery);
	}

	@Transactional
	public void recoverExpiredClaims(Instant now) {
		List<Long> expiredIds = deliveryRepository.findExpiredClaimIds(
				PushDeliveryStatus.SENDING, now, PageRequest.of(0, BATCH_SIZE));
		for (Long deliveryId : expiredIds) {
			SmartResponsePushDelivery delivery = deliveryRepository.findByIdForUpdate(deliveryId).orElse(null);
			if (delivery == null || delivery.getLeaseUntil() == null
					|| delivery.getLeaseUntil().isAfter(now)) {
				continue;
			}
			attemptRepository.findByPushDeliveryIdAndAttemptNumber(
							deliveryId, delivery.getAttemptCount())
					.ifPresent(attempt -> attempt.complete(
							PushAttemptOutcome.UNKNOWN, "FCM_RESULT_UNCONFIRMED", null, now));
			delivery.markUnknown();
			entityManager.flush();
		}
	}

	@Transactional
	public void recordDeviceReceipt(
			Long userId,
			Long deviceId,
			Long notificationId,
			za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceReceiptRequest.Event event) {
		FcmDeviceRegistration device = deviceRepository.findByDeviceIdAndUserId(deviceId, userId)
				.filter(FcmDeviceRegistration::isActive)
				.orElseThrow(() -> new ResourceNotFoundException("Notification device not found"));
		SmartResponseNotification notification = notificationRepository
				.findByNotificationIdAndRecipientUserId(notificationId, userId)
				.orElseThrow(() -> new ResourceNotFoundException("Notification not found"));
		if (notification.getChannel() != SmartResponseChannel.IN_APP) {
			throw new ResourceNotFoundException("Notification not found");
		}
		SmartResponsePushDelivery delivery = deliveryRepository
				.findByNotificationIdAndDeviceId(notification.getNotificationId(), device.getDeviceId())
				.orElseThrow(() -> new ResourceNotFoundException("Push delivery not found"));
		if (event == za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceReceiptRequest.Event.OPENED) {
			if (delivery.getStatus() != PushDeliveryStatus.SUBMITTED
					&& delivery.getStatus() != PushDeliveryStatus.SENDING
					&& delivery.getStatus() != PushDeliveryStatus.UNKNOWN
					&& delivery.getStatus() != PushDeliveryStatus.RECEIVED) {
				throw new ResourceConflictException("Push delivery cannot accept a client receipt in its current state");
			}
			delivery.markOpened(Instant.now());
		} else {
			if (delivery.getStatus() != PushDeliveryStatus.SUBMITTED
					&& delivery.getStatus() != PushDeliveryStatus.SENDING
					&& delivery.getStatus() != PushDeliveryStatus.UNKNOWN
					&& delivery.getStatus() != PushDeliveryStatus.RECEIVED) {
				throw new ResourceConflictException("Push delivery cannot accept a client receipt in its current state");
			}
			delivery.markReceived(Instant.now());
		}
		deliveryRepository.saveAndFlush(delivery);
		if (event == za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceReceiptRequest.Event.OPENED) {
			notification.markRead(Instant.now());
			notificationRepository.saveAndFlush(notification);
			pushOutboxService.cancelQueuedForNotification(notificationId);
		}
	}

	private Duration retryDelay(int attemptCount) {
		Duration delay = properties.getRetryInitialDelay();
		for (int attempt = 1; attempt < attemptCount; attempt++) {
			if (delay.compareTo(properties.getRetryMaximumDelay().dividedBy(2)) >= 0) {
				return properties.getRetryMaximumDelay();
			}
			delay = delay.multipliedBy(2);
		}
		return delay.compareTo(properties.getRetryMaximumDelay()) > 0
				? properties.getRetryMaximumDelay()
				: delay;
	}
}
