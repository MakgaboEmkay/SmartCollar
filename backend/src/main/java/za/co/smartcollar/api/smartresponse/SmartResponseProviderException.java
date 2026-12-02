package za.co.smartcollar.api.smartresponse;

public class SmartResponseProviderException extends RuntimeException {

	private final boolean retryable;
	private final String resultCode;

	public SmartResponseProviderException(boolean retryable, String resultCode) {
		super("The notification provider did not confirm delivery");
		if (resultCode == null || !resultCode.matches("[A-Z_]{1,40}")) {
			throw new IllegalArgumentException("A sanitized provider result code is required");
		}
		this.retryable = retryable;
		this.resultCode = resultCode;
	}

	public boolean isRetryable() {
		return retryable;
	}

	public String getResultCode() {
		return resultCode;
	}
}
