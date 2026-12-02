package za.co.smartcollar.api.auth.otp;

public class OtpDeliveryException extends RuntimeException {

	public OtpDeliveryException() {
		super("Authentication email could not be delivered");
	}
}
