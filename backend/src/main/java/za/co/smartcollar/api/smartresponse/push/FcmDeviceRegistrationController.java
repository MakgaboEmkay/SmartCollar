package za.co.smartcollar.api.smartresponse.push;

import jakarta.validation.Valid;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceReceiptRequest;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceRegistrationRequest;
import za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceRegistrationResponse;

@RestController
@RequestMapping("/api/users/me/notification-devices")
public class FcmDeviceRegistrationController {

	private final FcmDeviceRegistrationService registrationService;
	private final AuthenticatedUserIdService authenticatedUserIdService;
	private final SmartResponsePushQueueService pushQueueService;

	public FcmDeviceRegistrationController(
			FcmDeviceRegistrationService registrationService,
			AuthenticatedUserIdService authenticatedUserIdService,
			SmartResponsePushQueueService pushQueueService) {
		this.registrationService = registrationService;
		this.authenticatedUserIdService = authenticatedUserIdService;
		this.pushQueueService = pushQueueService;
	}

	@PostMapping
	public ResponseEntity<FcmDeviceRegistrationResponse> register(
			@Valid @RequestBody FcmDeviceRegistrationRequest request) {
		FcmDeviceRegistrationResponse response = registrationService.register(
				authenticatedUserIdService.requireCurrentUserId(), request);
		return ResponseEntity.status(HttpStatus.CREATED)
				.cacheControl(CacheControl.noStore())
				.body(response);
	}

	@DeleteMapping("/{deviceId}")
	public ResponseEntity<Void> deactivate(@PathVariable Long deviceId) {
		registrationService.deactivate(authenticatedUserIdService.requireCurrentUserId(), deviceId);
		return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build();
	}

	@PostMapping("/{deviceId}/receipts")
	public ResponseEntity<Void> recordReceipt(
			@PathVariable Long deviceId,
			@Valid @RequestBody FcmDeviceReceiptRequest request) {
		pushQueueService.recordDeviceReceipt(
				authenticatedUserIdService.requireCurrentUserId(),
				deviceId,
				request.notificationId(),
				request.event());
		return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build();
	}
}
