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
import za.co.smartcollar.api.telemetry.dto.SimulatorGatewayLocalEventBatchRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatorGatewayLocalEventBatchResponse;

@RestController
@RequestMapping("/api/device/v1/simulator/local-events")
public class SimulatorGatewayLocalEventController {

	private final SimulatorGatewayLocalEventService eventService;

	public SimulatorGatewayLocalEventController(SimulatorGatewayLocalEventService eventService) {
		this.eventService = eventService;
	}

	@PostMapping
	public ResponseEntity<SimulatorGatewayLocalEventBatchResponse> record(
			@AuthenticationPrincipal DevicePrincipal principal,
			@Valid @RequestBody SimulatorGatewayLocalEventBatchRequest request) {
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.body(eventService.record(principal, request));
	}
}
