package za.co.smartcollar.api.auth.otp;

import za.co.smartcollar.api.entity.OtpPurpose;

public interface OtpEmailSender {

	void requireConfigured();

	void sendCode(String recipient, OtpPurpose purpose, String code);
}
