package za.co.smartcollar.api.device;

import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import jakarta.validation.Valid;
import za.co.smartcollar.api.device.dto.DeviceCredentialProvisionRequest;
import za.co.smartcollar.api.device.dto.DeviceCredentialProvisionResponse;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;

@RestController
@RequestMapping("/api/farms/{farmId}/collars/{collarId}/device-credentials")
public class DeviceCredentialController {

	private final DeviceCredentialService credentialService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public DeviceCredentialController(
			DeviceCredentialService credentialService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.credentialService = credentialService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@PostMapping
	public ResponseEntity<DeviceCredentialProvisionResponse> provision(
			@PathVariable Long farmId,
			@PathVariable Long collarId,
			@Valid @RequestBody DeviceCredentialProvisionRequest request) {
		DeviceCredentialProvisionResponse response = credentialService.provision(
				authenticatedUserIdService.requireCurrentUserId(),
				farmId,
				collarId,
				request.expiresAt(),
				request.rotateCredentialId());
		return ResponseEntity.status(HttpStatus.CREATED)
				.header(HttpHeaders.CACHE_CONTROL, "no-store")
				.body(response);
	}

	@DeleteMapping("/{credentialId}")
	public ResponseEntity<Void> revoke(
			@PathVariable Long farmId,
			@PathVariable Long collarId,
			@PathVariable String credentialId) {
		credentialService.revoke(
				authenticatedUserIdService.requireCurrentUserId(), farmId, collarId, credentialId);
		return ResponseEntity.noContent()
				.header(HttpHeaders.CACHE_CONTROL, "no-store")
				.build();
	}
}
