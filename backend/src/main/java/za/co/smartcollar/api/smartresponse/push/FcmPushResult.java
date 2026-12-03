package za.co.smartcollar.api.smartresponse.push;

public record FcmPushResult(
		Outcome outcome,
		String resultCode,
		String providerMessageId,
		boolean invalidToken) {

	public enum Outcome {
		ACCEPTED,
		RETRYABLE_FAILURE,
		PERMANENT_FAILURE,
		UNKNOWN
	}

	public static FcmPushResult accepted(String messageId) {
		return new FcmPushResult(Outcome.ACCEPTED, "FCM_ACCEPTED", messageId, false);
	}

	public static FcmPushResult retryable(String code) {
		return new FcmPushResult(Outcome.RETRYABLE_FAILURE, code, null, false);
	}

	public static FcmPushResult permanent(String code, boolean invalidToken) {
		return new FcmPushResult(Outcome.PERMANENT_FAILURE, code, null, invalidToken);
	}

	public static FcmPushResult unknown(String code) {
		return new FcmPushResult(Outcome.UNKNOWN, code, null, false);
	}
}
