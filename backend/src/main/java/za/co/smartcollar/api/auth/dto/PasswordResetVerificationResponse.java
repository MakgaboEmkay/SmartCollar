package za.co.smartcollar.api.auth.dto;

public record PasswordResetVerificationResponse(
		String challengeId,
		String resetToken,
		long expiresInSeconds) {
}
