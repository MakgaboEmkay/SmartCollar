package za.co.smartcollar.api.smartresponse.push;

public enum PushAttemptOutcome {
	STARTED,
	SUBMITTED,
	RECEIVED,
	RETRYABLE_FAILURE,
	FINAL_FAILURE,
	UNKNOWN,
	INTERRUPTED
}
