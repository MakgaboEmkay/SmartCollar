package za.co.smartcollar.api.repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.TelemetryReading;

public interface TelemetryReadingRepository extends JpaRepository<TelemetryReading, Long> {

	Optional<TelemetryReading> findByCollarIdAndEventUuid(Long collarId, String eventUuid);

	Optional<TelemetryReading> findFirstByFarmIdAndCollarIdOrderByMeasuredAtDescReadingIdDesc(
			Long farmId, Long collarId);

	@Query("""
			select reading from TelemetryReading reading
			where reading.farmId = :farmId
				and reading.collarId = :collarId
				and (:fromTime is null or reading.measuredAt >= :fromTime)
				and (:toTime is null or reading.measuredAt <= :toTime)
			""")
	Page<TelemetryReading> findHistory(
			@Param("farmId") Long farmId,
			@Param("collarId") Long collarId,
			@Param("fromTime") java.time.Instant fromTime,
			@Param("toTime") java.time.Instant toTime,
			Pageable pageable);

	@Query("""
			select reading from TelemetryReading reading, CollarAnimalAssignment assignment
			where reading.assignmentId = assignment.assignmentId
				and reading.farmId = :farmId
				and assignment.farmId = :farmId
				and assignment.animalId = :animalId
				and reading.dataOrigin = 'PHYSICAL'
				and reading.measuredAt >= :fromTime
				and reading.measuredAt < :toTime
			""")
	List<TelemetryReading> findAnimalHistory(
			@Param("farmId") Long farmId,
			@Param("animalId") Long animalId,
			@Param("fromTime") Instant fromTime,
			@Param("toTime") Instant toTime,
			Pageable pageable);
}
