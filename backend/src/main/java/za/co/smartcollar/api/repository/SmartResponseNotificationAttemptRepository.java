package za.co.smartcollar.api.repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import za.co.smartcollar.api.entity.SmartResponseNotificationAttempt;

public interface SmartResponseNotificationAttemptRepository
		extends JpaRepository<SmartResponseNotificationAttempt, Long> {

	List<SmartResponseNotificationAttempt> findAllByNotificationIdInOrderByStartedAtAscAttemptIdAsc(
			Collection<Long> notificationIds);

	List<SmartResponseNotificationAttempt> findAllByNotificationIdOrderByStartedAtAscAttemptIdAsc(
			Long notificationId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	Optional<SmartResponseNotificationAttempt> findByNotificationIdAndAttemptNumber(
			Long notificationId, int attemptNumber);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	Optional<SmartResponseNotificationAttempt> findByAttemptIdAndNotificationId(
			Long attemptId, Long notificationId);
}
