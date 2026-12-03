package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.Collar;

public interface CollarRepository extends JpaRepository<Collar, Long> {

	List<Collar> findAllByAnimal_Id(Long animalId);

	List<Collar> findAllByFarm_Id(Long farmId);

	List<Collar> findAllByFarm_IdAndIdIn(Long farmId, List<Long> collarIds);

	Page<Collar> findAllByFarm_Id(Long farmId, Pageable pageable);

	Optional<Collar> findByIdAndFarm_Id(Long id, Long farmId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select collar from Collar collar where collar.id = :collarId and collar.farm.id = :farmId")
	Optional<Collar> findByIdAndFarm_IdForUpdate(
			@Param("collarId") Long collarId, @Param("farmId") Long farmId);

	boolean existsByFarm_Id(Long farmId);

	boolean existsByAnimal_IdAndFarm_Id(Long animalId, Long farmId);

	boolean existsByDeviceIdentifier(String deviceIdentifier);

	boolean existsByDeviceIdentifierAndIdNot(String deviceIdentifier, Long id);
}
