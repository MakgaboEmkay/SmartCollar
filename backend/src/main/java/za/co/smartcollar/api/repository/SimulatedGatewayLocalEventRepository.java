package za.co.smartcollar.api.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.SimulatedGatewayLocalEvent;

public interface SimulatedGatewayLocalEventRepository
		extends JpaRepository<SimulatedGatewayLocalEvent, String> {

	long countByGatewayIdAndFarmId(String gatewayId, Long farmId);
}
