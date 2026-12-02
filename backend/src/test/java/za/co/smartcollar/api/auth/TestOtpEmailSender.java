package za.co.smartcollar.api.auth;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import za.co.smartcollar.api.auth.otp.OtpEmailSender;
import za.co.smartcollar.api.entity.OtpPurpose;

public class TestOtpEmailSender implements OtpEmailSender {

	private final List<SentCode> sentCodes = new CopyOnWriteArrayList<>();

	@Override
	public void requireConfigured() {
	}

	@Override
	public void sendCode(String recipient, OtpPurpose purpose, String code) {
		sentCodes.add(new SentCode(recipient, purpose, code));
	}

	public String latestCode(String recipient, OtpPurpose purpose) {
		return sentCodes.stream()
				.filter(sent -> sent.recipient().equals(recipient) && sent.purpose() == purpose)
				.reduce((first, second) -> second)
				.orElseThrow(() -> new AssertionError("Expected an OTP email"))
				.code();
	}

	public int count(String recipient, OtpPurpose purpose) {
		return (int) sentCodes.stream()
				.filter(sent -> sent.recipient().equals(recipient) && sent.purpose() == purpose)
				.count();
	}

	public void clear() {
		sentCodes.clear();
	}

	private record SentCode(String recipient, OtpPurpose purpose, String code) {
	}
}
