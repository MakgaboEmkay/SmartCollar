package za.co.smartcollar.api.smartresponse;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.smartresponse.dto.SmartResponseNotificationResponse;

@RestController
@RequestMapping("/api/farms/{farmId}/smart-response")
public class SmartResponseController {

	private final SmartResponseNotificationService notificationService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SmartResponseController(
			SmartResponseNotificationService notificationService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.notificationService = notificationService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/notifications")
	public ResponseEntity<PageResponse<SmartResponseNotificationResponse>> notifications(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(notificationService.notifications(userId, farmId, page, size));
	}

	@GetMapping("/alerts/{alertId}/notifications")
	public ResponseEntity<PageResponse<SmartResponseNotificationResponse>> alertHistory(
			@PathVariable Long farmId,
			@PathVariable Long alertId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(notificationService.alertHistory(userId, farmId, alertId, page, size));
	}

	@PostMapping("/notifications/{notificationId}/read")
	public ResponseEntity<SmartResponseNotificationResponse> markRead(
			@PathVariable Long farmId,
			@PathVariable Long notificationId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return noStore(notificationService.markRead(userId, farmId, notificationId));
	}

	private <T> ResponseEntity<T> noStore(T response) {
		return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(response);
	}
}
