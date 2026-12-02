package za.co.smartcollar.api.auth.otp;

import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.OtpPurpose;

@Component
public class OtpCryptography {

	private static final String HMAC_ALGORITHM = "HmacSHA256";

	private final byte[] pepper;
	private final SecureRandom secureRandom = new SecureRandom();

	public OtpCryptography(@Value("${smartcollar.auth.otp.pepper:}") String configuredPepper) {
		this.pepper = StringUtils.hasText(configuredPepper)
				? configuredPepper.getBytes(StandardCharsets.UTF_8)
				: new byte[0];
	}

	public void requireConfigured() {
		if (pepper.length < 32) {
			throw new OtpConfigurationException(
					"OTP authentication requires SMARTCOLLAR_OTP_PEPPER to contain at least 32 bytes");
		}
	}

	public String newOtp() {
		return String.format(Locale.ROOT, "%06d", secureRandom.nextInt(1_000_000));
	}

	public String newResetToken() {
		byte[] token = new byte[32];
		secureRandom.nextBytes(token);
		return Base64.getUrlEncoder().withoutPadding().encodeToString(token);
	}

	public byte[] hashOtp(OtpPurpose purpose, String challengeId, String otp) {
		return hmac(purpose.name() + ":" + challengeId + ":" + otp);
	}

	public byte[] hashResetToken(String challengeId, String token) {
		return hmac("PASSWORD_RESET_TOKEN:" + challengeId + ":" + token);
	}

	public String hashRateLimitKey(String scope, String subject) {
		return HexFormat.of().formatHex(hmac("RATE_LIMIT:" + scope + ":" + subject));
	}

	public boolean matches(byte[] expectedHash, byte[] candidateHash) {
		return MessageDigest.isEqual(expectedHash, candidateHash);
	}

	private byte[] hmac(String value) {
		requireConfigured();
		try {
			Mac mac = Mac.getInstance(HMAC_ALGORITHM);
			mac.init(new SecretKeySpec(pepper, HMAC_ALGORITHM));
			return mac.doFinal(value.getBytes(StandardCharsets.UTF_8));
		} catch (GeneralSecurityException exception) {
			throw new IllegalStateException("OTP cryptographic service is unavailable", exception);
		}
	}
}
