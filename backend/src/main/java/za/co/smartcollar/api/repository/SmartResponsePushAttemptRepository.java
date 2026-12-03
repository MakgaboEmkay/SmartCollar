package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import za.co.smartcollar.api.entity.SmartResponsePushAttempt;

public interface SmartResponsePushAttemptRepository extends JpaRepository<SmartResponsePushAttempt, Long> {

	List<SmartResponsePushAttempt> findAllByPushDeliveryIdInOrderByStartedAtAscPushAttemptIdAsc(
			List<Long> pushDeliveryIds);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	Optional<SmartResponsePushAttempt> findByPushDeliveryIdAndAttemptNumber(
			Long pushDeliveryId, int attemptNumber);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	Optional<SmartResponsePushAttempt> findByPushAttemptIdAndPushDeliveryId(
			Long pushAttemptId, Long pushDeliveryId);
}
