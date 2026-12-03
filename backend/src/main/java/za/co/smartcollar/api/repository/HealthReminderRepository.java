package za.co.smartcollar.api.repository;

import java.time.Instant;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import za.co.smartcollar.api.entity.HealthReminder;
import za.co.smartcollar.api.smartcare.HealthReminderType;
import za.co.smartcollar.api.smartcare.HealthReminderStatus;

public interface HealthReminderRepository extends JpaRepository<HealthReminder, Long> {

	Page<HealthReminder> findAllByFarmIdAndAnimalIdOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndReminderTypeOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderType reminderType, Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndStatusOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderStatus status, Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndReminderTypeAndStatusOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderType reminderType, HealthReminderStatus status, Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndStatusAndDueAtBeforeOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderStatus status, Instant dueAt, Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndReminderTypeAndStatusAndDueAtBeforeOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderType reminderType, HealthReminderStatus status, Instant dueAt,
			Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndStatusAndDueAtGreaterThanEqualOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderStatus status, Instant dueAt, Pageable pageable);

	Page<HealthReminder> findAllByFarmIdAndAnimalIdAndReminderTypeAndStatusAndDueAtGreaterThanEqualOrderByDueAtAscReminderIdAsc(
			Long farmId, Long animalId, HealthReminderType reminderType, HealthReminderStatus status, Instant dueAt,
			Pageable pageable);

	Optional<HealthReminder> findByReminderIdAndFarmIdAndAnimalId(Long reminderId, Long farmId, Long animalId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			SELECT reminder FROM HealthReminder reminder
			WHERE reminder.reminderId = :reminderId
				AND reminder.farmId = :farmId
				AND reminder.animalId = :animalId
			""")
	Optional<HealthReminder> findForUpdate(
			@Param("reminderId") Long reminderId,
			@Param("farmId") Long farmId,
			@Param("animalId") Long animalId);
}
