package za.co.smartcollar.api.repository;

import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.VaccinationRecord;

public interface VaccinationRecordRepository extends JpaRepository<VaccinationRecord, Long> {

	Page<VaccinationRecord> findAllByFarmIdAndAnimalIdOrderByAdministeredOnDescRecordIdDesc(
			Long farmId, Long animalId, Pageable pageable);

	Optional<VaccinationRecord> findByRecordIdAndFarmIdAndAnimalId(Long recordId, Long farmId, Long animalId);
}
