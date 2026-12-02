package za.co.smartcollar.api.repository;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.HerdGuardianAlertResponse;

public interface HerdGuardianAlertResponseRepository extends JpaRepository<HerdGuardianAlertResponse, Long> {

	List<HerdGuardianAlertResponse> findAllByAlertIdOrderByCreatedAtAscResponseIdAsc(Long alertId);
}
