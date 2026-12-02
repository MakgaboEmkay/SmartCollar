package za.co.smartcollar.api.device.dto;

import java.time.Instant;

public record DeviceCredentialProvisionResponse(
		String credentialId,
		String credential,
		Instant expiresAt) {
}
