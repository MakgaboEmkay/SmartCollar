package za.co.smartcollar.api.herdguardian.ml;

public record MlInferenceOutcome(
		Status status,
		String failureCode,
		MlInferenceResponse response) {

	public enum Status {
		COMPLETED,
		INSUFFICIENT_HISTORY,
		MODEL_NOT_READY,
		MODEL_STALE,
		SERVICE_UNAVAILABLE,
		INVALID_RESPONSE
	}

	public static MlInferenceOutcome completed(MlInferenceResponse response) {
		return new MlInferenceOutcome(Status.COMPLETED, null, response);
	}

	public static MlInferenceOutcome unavailable(Status status, String failureCode) {
		if (status == Status.COMPLETED) {
			throw new IllegalArgumentException("A completed outcome requires an inference response");
		}
		return new MlInferenceOutcome(status, failureCode, null);
	}
}
