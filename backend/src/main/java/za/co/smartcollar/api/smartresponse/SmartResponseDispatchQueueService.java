package za.co.smartcollar.api.smartresponse;

import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.HerdGuardianDetection;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.entity.SmartResponseNotificationAttempt;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianDetectionRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationAttemptRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.service.FarmRole;

@Service
public class SmartResponseDispatchQueueService {

	private static final int BATCH_SIZE = 100;

	private final SmartResponseNotificationRepository notificationRepository;
	private final SmartResponseNotificationAttemptRepository attemptRepository;
	private final HerdGuardianAlertRepository alertRepository;
	private final HerdGuardianDetectionRepository detectionRepository;
	private final FarmMemberRepository farmMemberRepository;
	private final UserRepository userRepository;
	private final SmartResponseProperties properties;
	private final EntityManager entityManager;

	public SmartResponseDispatchQueueService(
			SmartResponseNotificationRepository notificationRepository,
			SmartResponseNotificationAttemptRepository attemptRepository,
			HerdGuardianAlertRepository alertRepository,
			HerdGuardianDetectionRepository detectionRepository,
			FarmMemberRepository farmMemberRepository,
			UserRepository userRepository,
			SmartResponseProperties properties,
			EntityManager entityManager) {
		this.notificationRepository = notificationRepository;
		this.attemptRepository = attemptRepository;
		this.alertRepository = alertRepository;
		this.detectionRepository = detectionRepository;
		this.farmMemberRepository = farmMemberRepository;
		this.userRepository = userRepository;
		this.properties = properties;
		this.entityManager = entityManager;
	}

	@Transactional(readOnly = true)
	public List<Long> dueNotificationIds(Instant now) {
		return notificationRepository.findDueIds(
				SmartResponseNotificationStatus.QUEUED,
				SmartResponseChannel.IN_APP,
				now,
				PageRequest.of(0, BATCH_SIZE));
	}

	@Transactional(readOnly = true)
	public SmartResponseChannel channel(Long notificationId) {
		return notificationRepository.findById(notificationId)
				.map(SmartResponseNotification::getChannel)
				.orElse(null);
	}

	@Transactional
	public Optional<SmartResponseDispatchClaim> claim(Long notificationId, Instant now) {
		SmartResponseNotification snapshot = notificationRepository.findById(notificationId).orElse(null);
		if (!isDue(snapshot, now)) {
			return Optional.empty();
		}
		HerdGuardianAlert alert = alertRepository
				.findByAlertIdAndFarmIdForUpdate(snapshot.getAlertId(), snapshot.getFarmId())
				.orElse(null);
		SmartResponseNotification notification = notificationRepository.findByIdForUpdate(notificationId)
				.orElse(null);
		if (!isDue(notification, now)) {
			return Optional.empty();
		}
		if (alert == null || !"ACTIVE".equals(alert.getState())) {
			notification.markCancelled();
			return Optional.empty();
		}

		FarmMember member = farmMemberRepository
				.findById_FarmIdAndId_UserId(notification.getFarmId(), notification.getRecipientUserId())
				.orElse(null);
		if (member == null || !isResponder(member.getRole())) {
			notification.markCancelled();
			return Optional.empty();
		}
		User recipient = userRepository.findById(notification.getRecipientUserId()).orElse(null);
		if (recipient == null || recipient.getPhoneNumber() == null
				|| recipient.getPhoneNumber().isBlank()) {
			notification.blockForMissingContact();
			return Optional.empty();
		}
		if (notification.getAttemptCount() >= properties.getMaximumAttempts()) {
			notification.markFailed();
			return Optional.empty();
		}

		notification.claim(now.plus(properties.getAttemptLease()));
		SmartResponseNotificationAttempt attempt = attemptRepository.saveAndFlush(
				new SmartResponseNotificationAttempt(
						notificationId, notification.getAttemptCount(), now));
		notificationRepository.saveAndFlush(notification);
		entityManager.refresh(notification);

		HerdGuardianDetection detection = detectionRepository
				.findByDetectionIdAndFarmId(alert.getDetectionId(), alert.getFarmId())
				.orElseThrow(() -> new IllegalStateException("Alert evidence is missing"));
		return Optional.of(new SmartResponseDispatchClaim(
				notificationId,
				attempt.getAttemptId(),
				new SmartResponseDelivery(
						notification.getChannel(),
						recipient.getPhoneNumber(),
						notification.getFarmId(),
						notification.getAlertId(),
						detection.getSeverity(),
						detection.getCategory(),
						notification.getIdempotencyKey())));
	}

	@Transactional
	public void deferForUnavailableProvider(Long notificationId, Instant now) {
		SmartResponseNotification snapshot = notificationRepository.findById(notificationId).orElse(null);
		if (!isDue(snapshot, now)) {
			return;
		}
		HerdGuardianAlert alert = alertRepository
				.findByAlertIdAndFarmIdForUpdate(snapshot.getAlertId(), snapshot.getFarmId())
				.orElse(null);
		SmartResponseNotification notification = notificationRepository.findByIdForUpdate(notificationId)
				.orElse(null);
		if (!isDue(notification, now)) {
			return;
		}
		if (alert == null || !"ACTIVE".equals(alert.getState())) {
			notification.markCancelled();
			return;
		}
		notification.deferUntil(now.plus(properties.getProviderUnavailableRetryDelay()));
	}

	@Transactional
	public void complete(
			Long notificationId,
			Long attemptId,
			boolean providerConfirmed,
			boolean retryable,
			String safeResultCode,
			Instant now) {
		SmartResponseNotification notification = notificationRepository.findByIdForUpdate(notificationId)
				.orElseThrow(() -> new IllegalStateException("Notification disappeared during dispatch"));
		SmartResponseNotificationAttempt attempt = attemptRepository
				.findByAttemptIdAndNotificationId(attemptId, notificationId)
				.orElseThrow(() -> new IllegalStateException("Notification attempt disappeared during dispatch"));

		if (providerConfirmed) {
			attempt.complete(SmartResponseAttemptOutcome.DELIVERED, "DELIVERY_CONFIRMED", now);
			notification.markDelivered(now);
			return;
		}

		SmartResponseAttemptOutcome outcome = retryable
				? SmartResponseAttemptOutcome.RETRYABLE_FAILURE
				: SmartResponseAttemptOutcome.FINAL_FAILURE;
		attempt.complete(outcome, safeResultCode, now);
		if (!retryable || notification.getAttemptCount() >= properties.getMaximumAttempts()) {
			notification.markFailed();
			return;
		}
		notification.deferUntil(now.plus(retryDelay(notification.getAttemptCount())));
	}

	@Transactional
	public void recoverExpiredClaims(Instant now) {
		List<Long> expiredIds = notificationRepository.findExpiredClaimIds(
				SmartResponseNotificationStatus.SENDING, now, PageRequest.of(0, BATCH_SIZE));
		for (Long notificationId : expiredIds) {
			SmartResponseNotification notification = notificationRepository.findByIdForUpdate(notificationId)
					.orElse(null);
			if (notification == null || notification.getLeaseUntil() == null
					|| notification.getLeaseUntil().isAfter(now)) {
				continue;
			}
			attemptRepository.findByNotificationIdAndAttemptNumber(
							notificationId, notification.getAttemptCount())
					.ifPresent(attempt -> attempt.complete(
							SmartResponseAttemptOutcome.INTERRUPTED, "WORKER_INTERRUPTED", now));
			if (notification.getAttemptCount() >= properties.getMaximumAttempts()) {
				notification.markFailed();
			} else {
				notification.deferUntil(now);
			}
		}
	}

	private boolean isDue(SmartResponseNotification notification, Instant now) {
		return notification != null
				&& notification.getStatus() == SmartResponseNotificationStatus.QUEUED
				&& !notification.getNextAttemptAt().isAfter(now);
	}

	private java.time.Duration retryDelay(int attemptCount) {
		java.time.Duration delay = properties.getRetryInitialDelay();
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

	private static boolean isResponder(String storedRole) {
		return FarmRole.fromStoredValue(storedRole)
				.filter(role -> role == FarmRole.OWNER || role == FarmRole.ADMIN || role == FarmRole.STAFF)
				.isPresent();
	}
}
