package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.SimulatedGateway;

public interface SimulatedGatewayRepository extends JpaRepository<SimulatedGateway, String> {

	Optional<SimulatedGateway> findByGatewayIdAndFarmId(String gatewayId, Long farmId);

	List<SimulatedGateway> findAllByFarmIdAndActiveTrueOrderByCreatedAtDesc(Long farmId);
}
