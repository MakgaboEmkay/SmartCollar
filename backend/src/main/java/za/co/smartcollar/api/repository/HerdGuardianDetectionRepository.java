package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.HerdGuardianDetection;

public interface HerdGuardianDetectionRepository extends JpaRepository<HerdGuardianDetection, Long> {

	boolean existsByReadingIdAndCategory(Long readingId, String category);

	Page<HerdGuardianDetection> findAllByFarmIdOrderByDetectedAtDescDetectionIdDesc(
			Long farmId, Pageable pageable);

	Page<HerdGuardianDetection> findAllByFarmIdAndAnimalIdOrderByDetectedAtDescDetectionIdDesc(
			Long farmId, Long animalId, Pageable pageable);

	Optional<HerdGuardianDetection> findByDetectionIdAndFarmId(Long detectionId, Long farmId);

	Page<HerdGuardianDetection> findAllByAlertIdAndFarmIdOrderByMeasuredAtDescDetectionIdDesc(
			Long alertId, Long farmId, Pageable pageable);

	long countByAlertIdAndFarmId(Long alertId, Long farmId);

	List<HerdGuardianDetection> findAllByAlertIdAndFarmIdOrderByMeasuredAtAscDetectionIdAsc(
			Long alertId, Long farmId);
}
