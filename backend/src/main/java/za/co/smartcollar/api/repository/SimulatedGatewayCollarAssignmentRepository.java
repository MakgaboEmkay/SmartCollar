package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.SimulatedGatewayCollarAssignment;

public interface SimulatedGatewayCollarAssignmentRepository
		extends JpaRepository<SimulatedGatewayCollarAssignment, Long> {

	Optional<SimulatedGatewayCollarAssignment> findByGatewayIdAndFarmIdAndCollarId(
			String gatewayId, Long farmId, Long collarId);

	Optional<SimulatedGatewayCollarAssignment> findByFarmIdAndCollarId(
			Long farmId, Long collarId);

	List<SimulatedGatewayCollarAssignment> findAllByGatewayIdAndFarmIdOrderByAssignedAtAsc(
			String gatewayId, Long farmId);

	boolean existsByGatewayIdAndFarmIdAndCollarId(String gatewayId, Long farmId, Long collarId);
}
