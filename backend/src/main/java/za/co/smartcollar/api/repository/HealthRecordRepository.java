package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.HealthRecord;

public interface HealthRecordRepository extends JpaRepository<HealthRecord, Long> {

	Page<HealthRecord> findAllByFarmIdAndAnimalIdOrderByOccurredAtDescRecordIdDesc(
			Long farmId, Long animalId, Pageable pageable);

	Optional<HealthRecord> findByRecordIdAndFarmIdAndAnimalId(
			Long recordId, Long farmId, Long animalId);

	List<HealthRecord> findAllByRecordIdInAndFarmIdAndAnimalId(
			List<Long> recordIds, Long farmId, Long animalId);
}
