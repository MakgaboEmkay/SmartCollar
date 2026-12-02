package za.co.smartcollar.api.telemetry;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.telemetry.dto.TelemetryBatchRequest;
import za.co.smartcollar.api.telemetry.dto.TelemetryBatchResponse;

@RestController
@RequestMapping("/api/device/v1/telemetry")
public class TelemetryBatchController {

	private final TelemetryIngestionService ingestionService;

	public TelemetryBatchController(TelemetryIngestionService ingestionService) {
		this.ingestionService = ingestionService;
	}

	@PostMapping("/batches")
	public ResponseEntity<TelemetryBatchResponse> ingest(
			@AuthenticationPrincipal DevicePrincipal principal,
			@RequestBody TelemetryBatchRequest batch) {
		TelemetryBatchResponse response = ingestionService.ingest(principal, batch);
		return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(response);
	}
}
