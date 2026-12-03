package za.co.smartcollar.api.repository;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.HealthRecordAlertLink;

public interface HealthRecordAlertLinkRepository extends JpaRepository<HealthRecordAlertLink, Long> {

	List<HealthRecordAlertLink> findAllByHealthRecordIdAndFarmIdAndAnimalIdOrderByLinkedAtDescLinkIdDesc(
			Long healthRecordId, Long farmId, Long animalId);
}
