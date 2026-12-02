package za.co.smartcollar.api.telemetry;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.telemetry.dto.TelemetryReadingResponse;

@RestController
@RequestMapping("/api/farms/{farmId}/collars/{collarId}/telemetry")
public class TelemetryReadController {

	private final TelemetryReadService telemetryReadService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public TelemetryReadController(
			TelemetryReadService telemetryReadService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.telemetryReadService = telemetryReadService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/latest")
	public ResponseEntity<TelemetryReadingResponse> latest(
			@PathVariable Long farmId, @PathVariable Long collarId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.body(telemetryReadService.latest(userId, farmId, collarId));
	}

	@GetMapping
	public ResponseEntity<PageResponse<TelemetryReadingResponse>> history(
			@PathVariable Long farmId,
			@PathVariable Long collarId,
			@RequestParam(required = false) String from,
			@RequestParam(required = false) String to,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		PageResponse<TelemetryReadingResponse> response = telemetryReadService.history(
				userId, farmId, collarId, from, to, page, size);
		return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(response);
	}
}
