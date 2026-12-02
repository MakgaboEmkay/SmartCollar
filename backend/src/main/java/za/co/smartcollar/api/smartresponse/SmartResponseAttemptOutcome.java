package za.co.smartcollar.api.smartresponse;

public enum SmartResponseAttemptOutcome {
	STARTED,
	DELIVERED,
	NOT_CONFIRMED,
	RETRYABLE_FAILURE,
	FINAL_FAILURE,
	INTERRUPTED
}
