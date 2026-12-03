package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.SmartResponsePushDelivery;
import za.co.smartcollar.api.smartresponse.push.PushDeliveryStatus;

public interface SmartResponsePushDeliveryRepository
		extends JpaRepository<SmartResponsePushDelivery, Long> {

	boolean existsByNotificationIdAndDeviceId(Long notificationId, Long deviceId);

	Optional<SmartResponsePushDelivery> findByNotificationIdAndDeviceId(Long notificationId, Long deviceId);

	List<SmartResponsePushDelivery> findAllByNotificationIdIn(Collection<Long> notificationIds);

	List<SmartResponsePushDelivery> findAllByNotificationId(Long notificationId);

	@Query("""
			select delivery.pushDeliveryId from SmartResponsePushDelivery delivery
			where delivery.status = :status and delivery.nextAttemptAt <= :now
			order by delivery.nextAttemptAt, delivery.pushDeliveryId
			""")
	List<Long> findDueIds(
			@Param("status") PushDeliveryStatus status,
			@Param("now") Instant now,
			Pageable pageable);

	@Query("""
			select delivery.pushDeliveryId from SmartResponsePushDelivery delivery
			where delivery.status = :status and delivery.leaseUntil <= :now
			order by delivery.leaseUntil, delivery.pushDeliveryId
			""")
	List<Long> findExpiredClaimIds(
			@Param("status") PushDeliveryStatus status,
			@Param("now") Instant now,
			Pageable pageable);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select delivery from SmartResponsePushDelivery delivery where delivery.pushDeliveryId = :id")
	Optional<SmartResponsePushDelivery> findByIdForUpdate(@Param("id") Long id);
}
