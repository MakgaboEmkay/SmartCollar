package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.Animal;

public interface AnimalRepository extends JpaRepository<Animal, Long> {

	List<Animal> findAllByFarm_Id(Long farmId);

	Page<Animal> findAllByFarm_Id(Long farmId, Pageable pageable);

	Optional<Animal> findByIdAndFarm_Id(Long id, Long farmId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select animal from Animal animal where animal.id = :animalId and animal.farm.id = :farmId")
	Optional<Animal> findByIdAndFarmIdForUpdate(
			@Param("animalId") Long animalId,
			@Param("farmId") Long farmId);

	boolean existsByIdAndFarm_Id(Long id, Long farmId);

	boolean existsByFarm_Id(Long farmId);

	boolean existsByFarm_IdAndTagIdentifier(Long farmId, String tagIdentifier);

	boolean existsByFarm_IdAndTagIdentifierAndIdNot(Long farmId, String tagIdentifier, Long id);
}
