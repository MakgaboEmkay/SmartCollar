package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.Collection;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.HerdGuardianAlert;

public interface HerdGuardianAlertRepository extends JpaRepository<HerdGuardianAlert, Long> {

	Page<HerdGuardianAlert> findAllByFarmIdAndStateInOrderByCreatedAtDescAlertIdDesc(
			Long farmId, Collection<String> states, Pageable pageable);

	Page<HerdGuardianAlert> findAllByFarmIdOrderByCreatedAtDescAlertIdDesc(
			Long farmId, Pageable pageable);

	Optional<HerdGuardianAlert> findByAlertIdAndFarmId(Long alertId, Long farmId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select alert from HerdGuardianAlert alert
			where alert.farmId = :farmId
				and alert.animalId = :animalId
				and alert.activeCategory = :category
				and alert.state in :states
			order by alert.alertId
			""")
	Optional<HerdGuardianAlert> findActiveAlertForUpdate(
			@Param("farmId") Long farmId,
			@Param("animalId") Long animalId,
			@Param("category") String category,
			@Param("states") Collection<String> states);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select alert from HerdGuardianAlert alert
			where alert.alertId = :alertId and alert.farmId = :farmId
			""")
	Optional<HerdGuardianAlert> findByAlertIdAndFarmIdForUpdate(
			@Param("alertId") Long alertId,
			@Param("farmId") Long farmId);
}
