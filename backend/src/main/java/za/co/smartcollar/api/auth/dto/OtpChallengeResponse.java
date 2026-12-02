package za.co.smartcollar.api.auth.dto;

public record OtpChallengeResponse(
		String challengeId,
		long expiresInSeconds,
		long resendAfterSeconds) {
}
