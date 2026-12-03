package za.co.smartcollar.api.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.SimulatedGatewayHealth;
import java.util.List;

public interface SimulatedGatewayHealthRepository
		extends JpaRepository<SimulatedGatewayHealth, Long> {

	List<SimulatedGatewayHealth> findAllByGatewayIdAndFarmId(String gatewayId, Long farmId);

	long countByGatewayIdAndFarmIdAndLastReportedAtAfter(
			String gatewayId, Long farmId, java.time.Instant cutoff);
}
