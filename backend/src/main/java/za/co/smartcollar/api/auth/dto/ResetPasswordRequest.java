package za.co.smartcollar.api.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ResetPasswordRequest(
		@NotBlank @Size(max = 36) String challengeId,
		@NotBlank @Size(max = 128) String resetToken,
		@NotBlank @Size(min = 12, max = 128) String newPassword) {
}
