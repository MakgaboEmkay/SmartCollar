package za.co.smartcollar.api.telemetry;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthResponse;

@RestController
@RequestMapping("/api/farms/{farmId}/collars/{collarId}/simulator/health")
public class SimulatorGatewayReadController {

	private final SimulatorGatewayHealthService healthService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SimulatorGatewayReadController(
			SimulatorGatewayHealthService healthService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.healthService = healthService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public ResponseEntity<SimulatorHealthResponse> get(
			@PathVariable Long farmId,
			@PathVariable Long collarId) {
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.body(healthService.get(
						authenticatedUserIdService.requireCurrentUserId(),
						farmId,
						collarId));
	}
}
