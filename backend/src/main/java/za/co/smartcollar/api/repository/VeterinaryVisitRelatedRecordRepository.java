package za.co.smartcollar.api.repository;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.VeterinaryVisitRelatedRecord;

public interface VeterinaryVisitRelatedRecordRepository
		extends JpaRepository<VeterinaryVisitRelatedRecord, Long> {

	List<VeterinaryVisitRelatedRecord> findAllByVisitRecordIdInAndFarmIdAndAnimalIdOrderByVisitRecordIdAscRelatedRecordIdAsc(
			List<Long> visitRecordIds, Long farmId, Long animalId);

	boolean existsByVisitRecordIdAndRelatedRecordIdAndFarmIdAndAnimalId(
			Long visitRecordId, Long relatedRecordId, Long farmId, Long animalId);
}
