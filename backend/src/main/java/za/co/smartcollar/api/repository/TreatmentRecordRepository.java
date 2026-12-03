package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.TreatmentRecord;

public interface TreatmentRecordRepository extends JpaRepository<TreatmentRecord, Long> {

	Page<TreatmentRecord> findAllByFarmIdAndAnimalIdOrderByStartedOnDescRecordIdDesc(
			Long farmId, Long animalId, Pageable pageable);

	Optional<TreatmentRecord> findByRecordIdAndFarmIdAndAnimalId(
			Long recordId, Long farmId, Long animalId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			SELECT treatment FROM TreatmentRecord treatment
			WHERE treatment.recordId = :recordId
				AND treatment.farmId = :farmId
				AND treatment.animalId = :animalId
			""")
	Optional<TreatmentRecord> findForUpdate(
			@Param("recordId") Long recordId,
			@Param("farmId") Long farmId,
			@Param("animalId") Long animalId);
}
