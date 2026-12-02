package za.co.smartcollar.api.herdguardian;

import jakarta.validation.Valid;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertActionRequest;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianDetectionResponse;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianMlAssessmentResponse;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;

@RestController
@RequestMapping("/api/farms/{farmId}/herd-guardian")
public class HerdGuardianController {

	private final HerdGuardianReadService readService;
	private final HerdGuardianAlertService alertService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public HerdGuardianController(
			HerdGuardianReadService readService,
			HerdGuardianAlertService alertService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.readService = readService;
		this.alertService = alertService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/detections")
	public ResponseEntity<PageResponse<HerdGuardianDetectionResponse>> detections(
			@PathVariable Long farmId,
			@RequestParam(required = false) Long animalId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.detections(userId, farmId, animalId, page, size));
	}

	@GetMapping("/alerts")
	public ResponseEntity<PageResponse<HerdGuardianAlertResponse>> activeAlerts(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.activeAlerts(userId, farmId, page, size));
	}

	@GetMapping("/ml-assessments/{readingId}")
	public ResponseEntity<HerdGuardianMlAssessmentResponse> mlAssessment(
			@PathVariable Long farmId, @PathVariable Long readingId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.mlAssessment(userId, farmId, readingId));
	}

	@GetMapping("/ml-assessments")
	public ResponseEntity<PageResponse<HerdGuardianMlAssessmentResponse>> mlAssessmentHistory(
			@PathVariable Long farmId,
			@RequestParam(required = false) Long animalId,
			@RequestParam(required = false) String status,
			@RequestParam(required = false) String from,
			@RequestParam(required = false) String to,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.mlAssessmentHistory(
				userId, farmId, animalId, status, from, to, page, size));
	}

	@GetMapping("/alerts/{alertId}")
	public ResponseEntity<HerdGuardianAlertResponse> alert(
			@PathVariable Long farmId, @PathVariable Long alertId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.alert(userId, farmId, alertId));
	}

	@GetMapping("/alerts/{alertId}/evidence")
	public ResponseEntity<PageResponse<HerdGuardianDetectionResponse>> alertEvidence(
			@PathVariable Long farmId,
			@PathVariable Long alertId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.alertEvidence(userId, farmId, alertId, page, size));
	}

	@PostMapping("/alerts/{alertId}/acknowledge")
	public ResponseEntity<HerdGuardianAlertResponse> acknowledge(
			@PathVariable Long farmId,
			@PathVariable Long alertId,
			@Valid @RequestBody(required = false) HerdGuardianAlertActionRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		String note = request == null ? null : request.note();
		return noStore(alertService.acknowledge(userId, farmId, alertId, note));
	}

	@PostMapping("/alerts/{alertId}/resolve")
	public ResponseEntity<HerdGuardianAlertResponse> resolve(
			@PathVariable Long farmId,
			@PathVariable Long alertId,
			@Valid @RequestBody(required = false) HerdGuardianAlertActionRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		String note = request == null ? null : request.note();
		return noStore(alertService.resolve(userId, farmId, alertId, note));
	}

	@GetMapping("/incidents")
	public ResponseEntity<PageResponse<HerdGuardianAlertResponse>> incidents(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(readService.incidents(userId, farmId, page, size));
	}

	private <T> ResponseEntity<T> noStore(T response) {
		return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(response);
	}
}
