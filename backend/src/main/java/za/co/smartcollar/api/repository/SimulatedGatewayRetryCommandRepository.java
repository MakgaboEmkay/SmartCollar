package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.SimulatedGatewayRetryCommand;

public interface SimulatedGatewayRetryCommandRepository
		extends JpaRepository<SimulatedGatewayRetryCommand, String> {

	List<SimulatedGatewayRetryCommand> findAllByGatewayIdAndCollarIdAndStatusOrderByRequestedAtAsc(
			String gatewayId, Long collarId, String status);

	Optional<SimulatedGatewayRetryCommand>
			findFirstByGatewayIdAndCollarIdAndEventUuidAndStatusOrderByRequestedAtDesc(
					String gatewayId, Long collarId, String eventUuid, String status);
}
