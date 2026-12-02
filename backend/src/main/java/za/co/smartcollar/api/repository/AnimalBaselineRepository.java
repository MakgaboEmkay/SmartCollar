package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.AnimalBaseline;

public interface AnimalBaselineRepository extends JpaRepository<AnimalBaseline, Long> {

	Optional<AnimalBaseline> findByAnimalIdAndFarmId(Long animalId, Long farmId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select baseline from AnimalBaseline baseline
			where baseline.animalId = :animalId and baseline.farmId = :farmId
			""")
	Optional<AnimalBaseline> findByAnimalIdAndFarmIdForUpdate(
			@Param("animalId") Long animalId,
			@Param("farmId") Long farmId);
}
