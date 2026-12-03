package za.co.smartcollar.api.repository;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.HealthTreatmentRevision;

public interface HealthTreatmentRevisionRepository extends JpaRepository<HealthTreatmentRevision, Long> {

	Page<HealthTreatmentRevision> findAllByTreatmentRecordIdAndFarmIdAndAnimalIdOrderByRevisionNumberDesc(
			Long recordId, Long farmId, Long animalId, Pageable pageable);

	long countByTreatmentRecordIdAndFarmIdAndAnimalId(Long recordId, Long farmId, Long animalId);
}
