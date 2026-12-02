package za.co.smartcollar.api.device.dto;

import java.time.Instant;
import jakarta.validation.constraints.Future;
import jakarta.validation.constraints.Pattern;

public record DeviceCredentialProvisionRequest(
		@Future Instant expiresAt,
		@Pattern(regexp = "(?i)[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")
		String rotateCredentialId) {
}
