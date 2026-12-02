package za.co.smartcollar.api.repository;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;

public interface CollarAnimalAssignmentRepository extends JpaRepository<CollarAnimalAssignment, Long> {
	List<CollarAnimalAssignment> findAllByCollarIdAndFarmIdOrderByStartedAtAsc(Long collarId, Long farmId);

	Optional<CollarAnimalAssignment> findFirstByCollarIdAndFarmIdAndEndedAtIsNull(Long collarId, Long farmId);

	boolean existsByCollarIdAndFarmId(Long collarId, Long farmId);

	@Query("""
			select count(assignment) from CollarAnimalAssignment assignment
			where assignment.collarId = :collarId and assignment.farmId = :farmId
			and (:endedAt is null or assignment.startedAt < :endedAt)
			and (assignment.endedAt is null or assignment.endedAt > :startedAt)
			""")
	long countOverlaps(@Param("collarId") Long collarId, @Param("farmId") Long farmId,
			@Param("startedAt") Instant startedAt, @Param("endedAt") Instant endedAt);

	List<CollarAnimalAssignment> findAllByAssignmentIdInAndCollarIdAndFarmId(
			Collection<Long> assignmentIds, Long collarId, Long farmId);

	@Query("""
			select assignment from CollarAnimalAssignment assignment
			where assignment.collarId = :collarId
				and assignment.farmId = :farmId
				and assignment.startedAt <= :measuredAt
				and (assignment.endedAt is null or assignment.endedAt > :measuredAt)
			order by assignment.startedAt desc
			""")
	List<CollarAnimalAssignment> findMatchingAssignments(
			@Param("collarId") Long collarId,
			@Param("farmId") Long farmId,
			@Param("measuredAt") Instant measuredAt);
}
