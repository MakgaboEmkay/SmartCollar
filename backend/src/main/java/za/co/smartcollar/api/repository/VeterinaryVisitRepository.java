package za.co.smartcollar.api.repository;

import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.VeterinaryVisit;

public interface VeterinaryVisitRepository extends JpaRepository<VeterinaryVisit, Long> {

	Page<VeterinaryVisit> findAllByFarmIdAndAnimalIdOrderByVisitedOnDescRecordIdDesc(
			Long farmId, Long animalId, Pageable pageable);

	Optional<VeterinaryVisit> findByRecordIdAndFarmIdAndAnimalId(
			Long recordId, Long farmId, Long animalId);
}
