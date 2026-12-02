package za.co.smartcollar.api.telemetry;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import jakarta.validation.Valid;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthResponse;

@RestController
@RequestMapping("/api/device/v1/simulator/health")
public class SimulatorGatewayDeviceController {

	private final SimulatorGatewayHealthService healthService;

	public SimulatorGatewayDeviceController(SimulatorGatewayHealthService healthService) {
		this.healthService = healthService;
	}

	@PostMapping
	public ResponseEntity<SimulatorHealthResponse> report(
			@AuthenticationPrincipal DevicePrincipal principal,
			@Valid @RequestBody SimulatorHealthRequest request) {
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.body(healthService.report(principal, request));
	}
}
