package za.co.smartcollar.api.service.exception;

public class FarmAccessDeniedException extends RuntimeException {

	public FarmAccessDeniedException(String message) {
		super(message);
	}
}
