package za.co.smartcollar.api.auth.otp;

import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class OtpSettings {

	private static final Duration CHALLENGE_TTL = Duration.ofMinutes(5);
	private static final Duration RESEND_COOLDOWN = Duration.ofSeconds(60);
	private static final int MAX_ATTEMPTS = 5;

	private final Duration resetTokenTtl;
	private final Duration rateLimitWindow;
	private final int loginAccountLimit;
	private final int loginIpLimit;
	private final int recoveryAccountLimit;
	private final int recoveryIpLimit;

	public OtpSettings(
			@Value("${smartcollar.auth.password-reset-token-ttl:PT10M}") Duration resetTokenTtl,
			@Value("${smartcollar.auth.otp.rate-limit-window:PT15M}") Duration rateLimitWindow,
			@Value("${smartcollar.auth.otp.login-account-limit:10}") int loginAccountLimit,
			@Value("${smartcollar.auth.otp.login-ip-limit:30}") int loginIpLimit,
			@Value("${smartcollar.auth.otp.recovery-account-limit:5}") int recoveryAccountLimit,
			@Value("${smartcollar.auth.otp.recovery-ip-limit:20}") int recoveryIpLimit) {
		this.resetTokenTtl = positive(resetTokenTtl, "Password-reset authorization lifetime");
		this.rateLimitWindow = positive(rateLimitWindow, "OTP rate-limit window");
		if (loginAccountLimit < 1 || loginIpLimit < 1
				|| recoveryAccountLimit < 1 || recoveryIpLimit < 1) {
			throw new IllegalArgumentException("OTP rate limits must be positive");
		}
		this.loginAccountLimit = loginAccountLimit;
		this.loginIpLimit = loginIpLimit;
		this.recoveryAccountLimit = recoveryAccountLimit;
		this.recoveryIpLimit = recoveryIpLimit;
	}

	public Duration challengeTtl() {
		return CHALLENGE_TTL;
	}

	public Duration resendCooldown() {
		return RESEND_COOLDOWN;
	}

	public Duration resetTokenTtl() {
		return resetTokenTtl;
	}

	public Duration rateLimitWindow() {
		return rateLimitWindow;
	}

	public int maxAttempts() {
		return MAX_ATTEMPTS;
	}

	public int loginAccountLimit() {
		return loginAccountLimit;
	}

	public int loginIpLimit() {
		return loginIpLimit;
	}

	public int recoveryAccountLimit() {
		return recoveryAccountLimit;
	}

	public int recoveryIpLimit() {
		return recoveryIpLimit;
	}

	private Duration positive(Duration duration, String name) {
		if (duration == null || duration.isZero() || duration.isNegative()) {
			throw new IllegalArgumentException(name + " must be positive");
		}
		return duration;
	}
}
