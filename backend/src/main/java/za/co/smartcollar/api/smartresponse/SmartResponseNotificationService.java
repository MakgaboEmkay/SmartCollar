package za.co.smartcollar.api.smartresponse;

import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.data.domain.Page;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.HerdGuardianDetection;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.entity.SmartResponseNotificationAttempt;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationAttemptRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.FarmRole;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.smartresponse.dto.SmartResponseAttemptResponse;
import za.co.smartcollar.api.smartresponse.dto.SmartResponseNotificationResponse;
import za.co.smartcollar.api.smartresponse.push.SmartResponsePushOutboxService;

@Service
public class SmartResponseNotificationService {

	private static final Set<FarmRole> RESPONDERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF);
	private static final Set<SmartResponseNotificationStatus> PENDING_EXTERNAL =
			Set.of(SmartResponseNotificationStatus.QUEUED);

	private final FarmAuthorizationService authorizationService;
	private final FarmMemberRepository farmMemberRepository;
	private final HerdGuardianAlertRepository alertRepository;
	private final SmartResponseNotificationRepository notificationRepository;
	private final SmartResponseNotificationAttemptRepository attemptRepository;
	private final SmartResponseProperties properties;
	private final EntityManager entityManager;
	private final SmartResponsePushOutboxService pushOutboxService;

	public SmartResponseNotificationService(
			FarmAuthorizationService authorizationService,
			FarmMemberRepository farmMemberRepository,
			HerdGuardianAlertRepository alertRepository,
			SmartResponseNotificationRepository notificationRepository,
			SmartResponseNotificationAttemptRepository attemptRepository,
			SmartResponseProperties properties,
			EntityManager entityManager,
			SmartResponsePushOutboxService pushOutboxService) {
		this.authorizationService = authorizationService;
		this.farmMemberRepository = farmMemberRepository;
		this.alertRepository = alertRepository;
		this.notificationRepository = notificationRepository;
		this.attemptRepository = attemptRepository;
		this.properties = properties;
		this.entityManager = entityManager;
		this.pushOutboxService = pushOutboxService;
	}

	@Transactional
	public void enqueueForAlert(HerdGuardianAlert alert, HerdGuardianDetection detection) {
		Instant createdAt = Instant.now();
		List<SmartResponseProperties.EscalationRule> rules = properties.getEscalationRules().stream()
				.filter(rule -> rule.getSeverity().equals(detection.getSeverity()))
				.sorted(Comparator.comparing(SmartResponseProperties.EscalationRule::getAfter)
						.thenComparing(rule -> rule.getChannel().name()))
				.toList();

		for (FarmMember member : farmMemberRepository.findAllByFarm_Id(alert.getFarmId())) {
			Long userId = member.getId().getUserId();
			createIfAbsent(alert, userId, SmartResponseChannel.IN_APP,
					SmartResponseNotificationStatus.AVAILABLE, 0, createdAt);
			if (!isResponder(member.getRole())) {
				continue;
			}
			for (int index = 0; index < rules.size(); index++) {
				SmartResponseProperties.EscalationRule rule = rules.get(index);
				createIfAbsent(
						alert,
						userId,
						rule.getChannel(),
						SmartResponseNotificationStatus.QUEUED,
						index + 1,
						createdAt.plus(rule.getAfter()));
			}
		}
	}

	private void createIfAbsent(
			HerdGuardianAlert alert,
			Long userId,
			SmartResponseChannel channel,
			SmartResponseNotificationStatus status,
			int step,
			Instant scheduledAt) {
		if (notificationRepository.existsByAlertIdAndRecipientUserIdAndChannelAndEscalationStep(
				alert.getAlertId(), userId, channel, step)) {
			return;
		}
		String idempotencyKey = alert.getAlertId() + ":" + userId + ":" + channel.name() + ":" + step;
		SmartResponseNotification notification = notificationRepository.save(new SmartResponseNotification(
				alert.getAlertId(),
				alert.getFarmId(),
				userId,
				channel,
				status,
				step,
				idempotencyKey,
				scheduledAt));
		if (status == SmartResponseNotificationStatus.AVAILABLE) {
			pushOutboxService.enqueueForInAppNotification(notification);
		}
	}

	@Transactional
	public void cancelPendingExternalForAlert(Long farmId, Long alertId) {
		List<SmartResponseNotification> pending = notificationRepository
				.findAllByAlertIdAndFarmIdAndStatusIn(alertId, farmId, PENDING_EXTERNAL);
		pending.stream()
				.filter(notification -> notification.getChannel() != SmartResponseChannel.IN_APP)
				.forEach(SmartResponseNotification::markCancelled);
		pushOutboxService.cancelQueuedForAlert(farmId, alertId);
	}

	@Transactional(readOnly = true)
	public PageResponse<SmartResponseNotificationResponse> notifications(
			Long userId, Long farmId, int page, int size) {
		authorizationService.requireAccess(userId, farmId);
		Page<SmartResponseNotification> notifications = notificationRepository
				.findAllByFarmIdAndRecipientUserIdOrderByCreatedAtDescNotificationIdDesc(
						farmId, userId, Pagination.byMemberId(page, size));
		return mapPage(notifications);
	}

	@Transactional(readOnly = true)
	public PageResponse<SmartResponseNotificationResponse> alertHistory(
			Long userId, Long farmId, Long alertId, int page, int size) {
		authorizationService.requireRole(userId, farmId, RESPONDERS);
		alertRepository.findByAlertIdAndFarmId(alertId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Alert not found in this farm"));
		Page<SmartResponseNotification> notifications = notificationRepository
				.findAllByFarmIdAndAlertIdOrderByCreatedAtDescNotificationIdDesc(
						farmId, alertId, Pagination.byMemberId(page, size));
		return mapPage(notifications);
	}

	private PageResponse<SmartResponseNotificationResponse> mapPage(
			Page<SmartResponseNotification> notifications) {
		List<Long> notificationIds = notifications.getContent().stream()
				.map(SmartResponseNotification::getNotificationId)
				.toList();
		Map<Long, List<SmartResponseNotificationAttempt>> attemptsByNotification =
				notificationIds.isEmpty()
						? Map.of()
						: attemptRepository.findAllByNotificationIdInOrderByStartedAtAscAttemptIdAsc(
										notificationIds)
								.stream()
								.collect(Collectors.groupingBy(
										SmartResponseNotificationAttempt::getNotificationId));
		return PageResponse.from(notifications, notification ->
				toResponse(notification, attemptsByNotification.getOrDefault(
						notification.getNotificationId(), List.of())));
	}

	@Transactional
	public SmartResponseNotificationResponse markRead(Long userId, Long farmId, Long notificationId) {
		authorizationService.requireAccess(userId, farmId);
		SmartResponseNotification notification = notificationRepository
				.findByIdForUpdate(notificationId)
				.orElseThrow(() -> new ResourceNotFoundException("Notification not found in this farm"));
		if (!notification.getFarmId().equals(farmId)
				|| !notification.getRecipientUserId().equals(userId)) {
			throw new ResourceNotFoundException("Notification not found in this farm");
		}
		if (notification.getChannel() != SmartResponseChannel.IN_APP) {
			throw new ResourceConflictException("Only in-app notifications can be marked as read");
		}
		notification.markRead(Instant.now());
		notificationRepository.saveAndFlush(notification);
		pushOutboxService.cancelQueuedForNotification(notificationId);
		entityManager.refresh(notification);
		List<SmartResponseNotificationAttempt> attempts = attemptRepository
				.findAllByNotificationIdOrderByStartedAtAscAttemptIdAsc(notificationId);
		return toResponse(notification, attempts);
	}

	private SmartResponseNotificationResponse toResponse(
			SmartResponseNotification notification,
			List<SmartResponseNotificationAttempt> attempts) {
		List<SmartResponseAttemptResponse> attemptResponses = new ArrayList<>(attempts.size());
		for (SmartResponseNotificationAttempt attempt : attempts) {
			attemptResponses.add(new SmartResponseAttemptResponse(
					attempt.getAttemptId(),
					attempt.getAttemptNumber(),
					attempt.getOutcome().name(),
					attempt.getResultCode(),
					attempt.getStartedAt(),
					attempt.getCompletedAt()));
		}
		return new SmartResponseNotificationResponse(
				notification.getNotificationId(),
				notification.getFarmId(),
				notification.getAlertId(),
				notification.getChannel().name(),
				notification.getStatus().name(),
				notification.getEscalationStep(),
				notification.getScheduledAt(),
				notification.getNextAttemptAt(),
				notification.getCreatedAt(),
				notification.getReadAt(),
				notification.getConfirmedDeliveredAt(),
				notification.getAttemptCount(),
				attemptResponses);
	}

	private static boolean isResponder(String storedRole) {
		return FarmRole.fromStoredValue(storedRole).filter(RESPONDERS::contains).isPresent();
	}
}
