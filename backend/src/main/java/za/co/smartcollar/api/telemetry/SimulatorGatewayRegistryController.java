package za.co.smartcollar.api.telemetry;

import java.util.List;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import jakarta.validation.Valid;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.telemetry.dto.SimulatedGatewayCreateRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatedGatewayRegistrationResponse;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthResponse;
import za.co.smartcollar.api.telemetry.dto.SimulatorRetryCommandResponse;

@RestController
@RequestMapping("/api/farms/{farmId}/simulated-gateways")
public class SimulatorGatewayRegistryController {

	private final SimulatorGatewayHealthService healthService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SimulatorGatewayRegistryController(
			SimulatorGatewayHealthService healthService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.healthService = healthService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@PostMapping
	public ResponseEntity<SimulatedGatewayRegistrationResponse> register(
			@PathVariable Long farmId,
			@Valid @RequestBody SimulatedGatewayCreateRequest request) {
		SimulatedGatewayRegistrationResponse response = healthService.register(
				authenticatedUserIdService.requireCurrentUserId(), farmId, request);
		return ResponseEntity.status(HttpStatus.CREATED)
				.cacheControl(CacheControl.noStore())
				.body(response);
	}

	@GetMapping
	public ResponseEntity<List<SimulatedGatewayRegistrationResponse>> list(
			@PathVariable Long farmId) {
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.body(healthService.list(
						authenticatedUserIdService.requireCurrentUserId(), farmId));
	}

	@PostMapping("/{gatewayId}/collars/{collarId}/rejected-events/{eventUuid}/retry")
	public ResponseEntity<SimulatorRetryCommandResponse> retryRejectedReading(
			@PathVariable Long farmId,
			@PathVariable String gatewayId,
			@PathVariable Long collarId,
			@PathVariable String eventUuid) {
		return ResponseEntity.accepted()
				.cacheControl(CacheControl.noStore())
				.body(healthService.requestRetry(
						authenticatedUserIdService.requireCurrentUserId(),
						farmId,
						gatewayId,
						collarId,
						eventUuid));
	}
}
