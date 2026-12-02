package za.co.smartcollar.api.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record OtpVerificationRequest(
		@NotBlank @Size(max = 36) String challengeId,
		@NotBlank @Size(max = 64) String code) {
}
