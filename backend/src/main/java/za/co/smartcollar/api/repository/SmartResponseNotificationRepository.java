package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationStatus;

public interface SmartResponseNotificationRepository
		extends JpaRepository<SmartResponseNotification, Long> {

	boolean existsByAlertIdAndRecipientUserIdAndChannelAndEscalationStep(
			Long alertId, Long recipientUserId, SmartResponseChannel channel, int escalationStep);

	Page<SmartResponseNotification> findAllByFarmIdAndRecipientUserIdOrderByCreatedAtDescNotificationIdDesc(
			Long farmId, Long recipientUserId, Pageable pageable);

	Page<SmartResponseNotification> findAllByFarmIdAndAlertIdOrderByCreatedAtDescNotificationIdDesc(
			Long farmId, Long alertId, Pageable pageable);

	Optional<SmartResponseNotification> findByNotificationIdAndFarmIdAndRecipientUserId(
			Long notificationId, Long farmId, Long recipientUserId);

	Optional<SmartResponseNotification> findByNotificationIdAndRecipientUserId(
			Long notificationId, Long recipientUserId);

	List<SmartResponseNotification> findAllByRecipientUserIdAndChannelAndStatusAndReadAtIsNull(
			Long recipientUserId,
			SmartResponseChannel channel,
			SmartResponseNotificationStatus status);

	List<SmartResponseNotification> findAllByAlertIdAndFarmId(Long alertId, Long farmId);

	List<SmartResponseNotification> findAllByAlertIdAndFarmIdAndStatusIn(
			Long alertId, Long farmId, Collection<SmartResponseNotificationStatus> statuses);

	@Query("""
			select notification.notificationId from SmartResponseNotification notification
			where notification.status = :status
				and notification.channel <> :inApp
				and notification.nextAttemptAt <= :now
			order by notification.nextAttemptAt, notification.notificationId
			""")
	List<Long> findDueIds(
			@Param("status") SmartResponseNotificationStatus status,
			@Param("inApp") SmartResponseChannel inApp,
			@Param("now") Instant now,
			Pageable pageable);

	@Query("""
			select notification.notificationId from SmartResponseNotification notification
			where notification.status = :status and notification.leaseUntil <= :now
			order by notification.leaseUntil, notification.notificationId
			""")
	List<Long> findExpiredClaimIds(
			@Param("status") SmartResponseNotificationStatus status,
			@Param("now") Instant now,
			Pageable pageable);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select notification from SmartResponseNotification notification
			where notification.notificationId = :notificationId
			""")
	Optional<SmartResponseNotification> findByIdForUpdate(
			@Param("notificationId") Long notificationId);
}
