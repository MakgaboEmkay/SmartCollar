package za.co.smartcollar.api.repository;

import java.time.Instant;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.HerdGuardianMlAssessment;

public interface HerdGuardianMlAssessmentRepository
		extends JpaRepository<HerdGuardianMlAssessment, Long> {

	boolean existsByReadingId(Long readingId);

	Optional<HerdGuardianMlAssessment> findByReadingIdAndFarmId(Long readingId, Long farmId);

	@Query(
			value = """
					SELECT assessment FROM HerdGuardianMlAssessment assessment
					WHERE assessment.farmId = :farmId
						AND (:animalId IS NULL OR assessment.animalId = :animalId)
						AND (:status IS NULL OR assessment.status = :status)
						AND (:fromTime IS NULL OR assessment.measuredAt >= :fromTime)
						AND (:toTime IS NULL OR assessment.measuredAt <= :toTime)
					ORDER BY assessment.measuredAt DESC,
						assessment.assessedAt DESC,
						assessment.assessmentId DESC
					""",
			countQuery = """
					SELECT COUNT(assessment) FROM HerdGuardianMlAssessment assessment
					WHERE assessment.farmId = :farmId
						AND (:animalId IS NULL OR assessment.animalId = :animalId)
						AND (:status IS NULL OR assessment.status = :status)
						AND (:fromTime IS NULL OR assessment.measuredAt >= :fromTime)
						AND (:toTime IS NULL OR assessment.measuredAt <= :toTime)
					""")
	Page<HerdGuardianMlAssessment> findHistory(
			@Param("farmId") Long farmId,
			@Param("animalId") Long animalId,
			@Param("status") String status,
			@Param("fromTime") Instant fromTime,
			@Param("toTime") Instant toTime,
			Pageable pageable);
}
