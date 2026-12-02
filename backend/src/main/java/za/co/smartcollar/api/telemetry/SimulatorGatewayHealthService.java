package za.co.smartcollar.api.telemetry;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.SimulatedGatewayHealth;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayHealthRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthResponse;

@Service
public class SimulatorGatewayHealthService {

	private static final String SIMULATED_MODE = "UNITY_SIMULATED";

	private final CollarRepository collarRepository;
	private final SimulatedGatewayHealthRepository healthRepository;
	private final FarmAuthorizationService authorizationService;

	public SimulatorGatewayHealthService(
			CollarRepository collarRepository,
			SimulatedGatewayHealthRepository healthRepository,
			FarmAuthorizationService authorizationService) {
		this.collarRepository = collarRepository;
		this.healthRepository = healthRepository;
		this.authorizationService = authorizationService;
	}

	@Transactional
	public SimulatorHealthResponse report(DevicePrincipal principal, SimulatorHealthRequest request) {
		if (principal == null || request == null) {
			throw new IllegalArgumentException("Authenticated simulator health data is required");
		}
		if (request.queuedTelemetryCount() == null || request.rejectedTelemetryCount() == null) {
			throw new IllegalArgumentException("Simulator queue counts are required");
		}
		if (request.rejectedTelemetryCount() > request.queuedTelemetryCount()) {
			throw new IllegalArgumentException("Rejected telemetry cannot exceed the queued telemetry count");
		}

		Collar collar = collarRepository
				.findByIdAndFarm_IdForUpdate(principal.collarId(), principal.farmId())
				.orElseThrow(() -> new ResourceNotFoundException("Simulator collar not found"));
		if (!collar.isActive()) {
			throw new ResourceConflictException("Health cannot be reported for an inactive collar");
		}
		if (!"SIMULATED".equals(collar.getCollarType())) {
			throw new ResourceConflictException("Simulator health is only available for simulated collars");
		}

		Instant reportedAt = Instant.now().truncatedTo(ChronoUnit.MICROS);
		SimulatedGatewayHealth health = healthRepository.findById(collar.getId())
				.orElseGet(() -> new SimulatedGatewayHealth(
						collar.getId(),
						principal.farmId(),
						reportedAt,
						request.queuedTelemetryCount(),
						request.rejectedTelemetryCount()));
		health.report(
				reportedAt,
				request.queuedTelemetryCount(),
				request.rejectedTelemetryCount());
		healthRepository.saveAndFlush(health);
		return toResponse(health);
	}

	@Transactional(readOnly = true)
	public SimulatorHealthResponse get(Long userId, Long farmId, Long collarId) {
		authorizationService.requireAccess(userId, farmId);
		collarRepository.findByIdAndFarm_Id(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
		SimulatedGatewayHealth health = healthRepository.findById(collarId)
				.filter(item -> item.getFarmId().equals(farmId))
				.orElseThrow(() -> new ResourceNotFoundException("Simulator health has not been reported"));
		return toResponse(health);
	}

	private SimulatorHealthResponse toResponse(SimulatedGatewayHealth health) {
		return new SimulatorHealthResponse(
				health.getCollarId(),
				health.getFarmId(),
				SIMULATED_MODE,
				health.getLastReportedAt(),
				health.getQueuedTelemetryCount(),
				health.getRejectedTelemetryCount());
	}
}
