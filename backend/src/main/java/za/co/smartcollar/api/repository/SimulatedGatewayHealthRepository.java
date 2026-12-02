package za.co.smartcollar.api.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.SimulatedGatewayHealth;

public interface SimulatedGatewayHealthRepository
		extends JpaRepository<SimulatedGatewayHealth, Long> {
}
