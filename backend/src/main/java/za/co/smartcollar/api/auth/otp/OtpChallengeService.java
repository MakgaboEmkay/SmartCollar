package za.co.smartcollar.api.auth.otp;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.auth.dto.LoginResponse;
import za.co.smartcollar.api.auth.dto.OtpChallengeResponse;
import za.co.smartcollar.api.auth.dto.PasswordResetVerificationResponse;
import za.co.smartcollar.api.auth.dto.UserResponse;
import za.co.smartcollar.api.entity.OtpChallenge;
import za.co.smartcollar.api.entity.OtpPurpose;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.OtpChallengeRepository;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.UserService;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class OtpChallengeService {

	private final OtpChallengeRepository challengeRepository;
	private final UserRepository userRepository;
	private final UserService userService;
	private final OtpCryptography cryptography;
	private final OtpEmailSender emailSender;
	private final OtpRateLimiter rateLimiter;
	private final OtpSettings settings;
	private final PasswordEncoder passwordEncoder;
	private final JwtTokenService jwtTokenService;

	public OtpChallengeService(
			OtpChallengeRepository challengeRepository,
			UserRepository userRepository,
			UserService userService,
			OtpCryptography cryptography,
			OtpEmailSender emailSender,
			OtpRateLimiter rateLimiter,
			OtpSettings settings,
			PasswordEncoder passwordEncoder,
			JwtTokenService jwtTokenService) {
		this.challengeRepository = challengeRepository;
		this.userRepository = userRepository;
		this.userService = userService;
		this.cryptography = cryptography;
		this.emailSender = emailSender;
		this.rateLimiter = rateLimiter;
		this.settings = settings;
		this.passwordEncoder = passwordEncoder;
		this.jwtTokenService = jwtTokenService;
	}

	public void enforceLoginRateLimits(String email, String remoteAddress) {
		cryptography.requireConfigured();
		if (!rateLimiter.allow("login-ip", safeSubject(remoteAddress),
				settings.loginIpLimit(), settings.rateLimitWindow())
				|| !rateLimiter.allow("login-account", normalizeEmail(email),
						settings.loginAccountLimit(), settings.rateLimitWindow())) {
			throw new OtpRateLimitException();
		}
	}

	@Transactional
	public OtpChallengeIssue beginLoginChallenge(User user) {
		cryptography.requireConfigured();
		emailSender.requireConfigured();
		return issueChallenge(user, OtpPurpose.LOGIN);
	}

	@Transactional
	public OtpChallengeIssue requestPasswordReset(String email, String remoteAddress) {
		cryptography.requireConfigured();
		emailSender.requireConfigured();
		if (!rateLimiter.allow("recovery-ip", safeSubject(remoteAddress),
				settings.recoveryIpLimit(), settings.rateLimitWindow())
				|| !rateLimiter.allow("recovery-account", normalizeEmail(email),
						settings.recoveryAccountLimit(), settings.rateLimitWindow())) {
			return genericIssue();
		}

		User user = userRepository.findByEmail(normalizeEmail(email)).orElse(null);
		return user == null ? genericIssue() : issueChallenge(user, OtpPurpose.PASSWORD_RESET);
	}

	@Transactional
	public OtpChallengeIssue resend(String challengeId, String remoteAddress) {
		cryptography.requireConfigured();
		OtpChallenge challenge = challengeRepository.findByIdForUpdate(challengeId)
				.orElseThrow(OtpVerificationException::new);
		Instant now = Instant.now();
		if (challenge.getInvalidatedAt() != null
				|| challenge.getVerifiedAt() != null
				|| !challenge.getExpiresAt().isAfter(now)
				|| challenge.getAttemptCount() >= settings.maxAttempts()) {
			throw new OtpVerificationException();
		}

		boolean login = challenge.getPurpose() == OtpPurpose.LOGIN;
		int ipLimit = login ? settings.loginIpLimit() : settings.recoveryIpLimit();
		int accountLimit = login ? settings.loginAccountLimit() : settings.recoveryAccountLimit();
		if (!rateLimiter.allow("resend-ip", safeSubject(remoteAddress), ipLimit, settings.rateLimitWindow())
				|| !rateLimiter.allow("resend-account", challenge.getUser().getEmail(),
						accountLimit, settings.rateLimitWindow())) {
			throw new OtpRateLimitException();
		}

		long cooldownRemaining = remainingSeconds(challenge.getLastSentAt().plus(settings.resendCooldown()), now);
		if (cooldownRemaining > 0) {
			return new OtpChallengeIssue(
					response(challenge.getChallengeId(), challenge.getExpiresAt(), now, cooldownRemaining), false);
		}
		emailSender.requireConfigured();
		String otp = cryptography.newOtp();
		challenge.issueReplacementOtp(
				cryptography.hashOtp(challenge.getPurpose(), challenge.getChallengeId(), otp),
				now,
				now.plus(settings.challengeTtl()));
		try {
			emailSender.sendCode(challenge.getUser().getEmail(), challenge.getPurpose(), otp);
		} catch (OtpDeliveryException deliveryException) {
			challenge.invalidate(now);
			return new OtpChallengeIssue(
					response(challenge.getChallengeId(), challenge.getExpiresAt(), now, 0), true);
		}
		return new OtpChallengeIssue(
				response(challenge.getChallengeId(), challenge.getExpiresAt(), now,
						settings.resendCooldown().toSeconds()), false);
	}

	@Transactional
	public Optional<LoginResponse> verifyLoginOtp(String challengeId, String code) {
		OtpChallenge challenge = challengeRepository.findForUpdate(challengeId, OtpPurpose.LOGIN).orElse(null);
		Instant now = Instant.now();
		if (!isUsable(challenge, now)) {
			if (challenge != null && challenge.getInvalidatedAt() == null) {
				challenge.invalidate(now);
			}
			return Optional.empty();
		}
		if (!matches(challenge, code)) {
			challenge.recordFailedAttempt(settings.maxAttempts(), now);
			return Optional.empty();
		}

		challenge.verify(now);
		JwtTokenService.IssuedToken token = jwtTokenService.issueAccessToken(challenge.getUser());
		return Optional.of(new LoginResponse(
				token.value(),
				"Bearer",
				token.expiresInSeconds(),
				UserResponse.from(challenge.getUser())));
	}

	@Transactional
	public Optional<PasswordResetVerificationResponse> verifyPasswordResetOtp(String challengeId, String code) {
		OtpChallenge challenge = challengeRepository
				.findForUpdate(challengeId, OtpPurpose.PASSWORD_RESET)
				.orElse(null);
		Instant now = Instant.now();
		if (!isUsable(challenge, now)) {
			if (challenge != null && challenge.getInvalidatedAt() == null) {
				challenge.invalidate(now);
			}
			return Optional.empty();
		}
		if (!matches(challenge, code)) {
			challenge.recordFailedAttempt(settings.maxAttempts(), now);
			return Optional.empty();
		}

		challenge.verify(now);
		String resetToken = cryptography.newResetToken();
		challenge.issueResetAuthorization(
				cryptography.hashResetToken(challenge.getChallengeId(), resetToken),
				now.plus(settings.resetTokenTtl()));
		return Optional.of(new PasswordResetVerificationResponse(
				challenge.getChallengeId(), resetToken, settings.resetTokenTtl().toSeconds()));
	}

	@Transactional
	public boolean resetPassword(String challengeId, String resetToken, String newPassword) {
		OtpChallenge challenge = challengeRepository.findById(challengeId).orElse(null);
		if (challenge == null || challenge.getPurpose() != OtpPurpose.PASSWORD_RESET) {
			return false;
		}

		userRepository.findByIdForUpdate(challenge.getUser().getId())
				.orElseThrow(() -> new ResourceNotFoundException("User not found"));
		challenge = challengeRepository.findByIdForUpdate(challengeId).orElse(null);
		Instant now = Instant.now();
		if (challenge == null || challenge.getPurpose() != OtpPurpose.PASSWORD_RESET
				|| challenge.getInvalidatedAt() != null || challenge.getVerifiedAt() == null
				|| challenge.getResetTokenHash() == null
				|| challenge.getResetTokenExpiresAt() == null
				|| !challenge.getResetTokenExpiresAt().isAfter(now)
				|| !cryptography.matches(
						challenge.getResetTokenHash(),
						cryptography.hashResetToken(challengeId, resetToken))) {
			return false;
		}
		validateNewPassword(newPassword);

		userService.updatePasswordHash(challenge.getUser().getId(), passwordEncoder.encode(newPassword));
		challenge.consumeResetAuthorization(now);
		challengeRepository.invalidateOutstanding(
				challenge.getUser().getId(), OtpPurpose.PASSWORD_RESET, now);
		challengeRepository.invalidateOutstanding(challenge.getUser().getId(), OtpPurpose.LOGIN, now);
		return true;
	}

	private OtpChallengeIssue issueChallenge(User requestedUser, OtpPurpose purpose) {
		User user = userRepository.findByIdForUpdate(requestedUser.getId())
				.orElseThrow(() -> new ResourceNotFoundException("User not found"));
		Instant now = Instant.now();
		challengeRepository.deleteInactiveForUser(user.getId(), now);
		String challengeId = UUID.randomUUID().toString();
		String otp = cryptography.newOtp();
		challengeRepository.invalidateOutstanding(user.getId(), purpose, now);
		OtpChallenge challenge = new OtpChallenge(
				challengeId,
				user,
				purpose,
				cryptography.hashOtp(purpose, challengeId, otp),
				now,
				now.plus(settings.challengeTtl()));
		challengeRepository.saveAndFlush(challenge);
		try {
			emailSender.sendCode(user.getEmail(), purpose, otp);
		} catch (OtpDeliveryException deliveryException) {
			challenge.invalidate(now);
			return new OtpChallengeIssue(
					response(challengeId, challenge.getExpiresAt(), now, 0), true);
		}
		return new OtpChallengeIssue(
				response(challengeId, challenge.getExpiresAt(), now,
						settings.resendCooldown().toSeconds()), false);
	}

	private OtpChallengeIssue genericIssue() {
		return new OtpChallengeIssue(
				new OtpChallengeResponse(
						UUID.randomUUID().toString(),
						settings.challengeTtl().toSeconds(),
						settings.resendCooldown().toSeconds()),
				false);
	}

	private OtpChallengeResponse response(
			String challengeId, Instant expiresAt, Instant now, long resendAfterSeconds) {
		return new OtpChallengeResponse(
				challengeId,
				remainingSeconds(expiresAt, now),
				Math.max(0, resendAfterSeconds));
	}

	private boolean isUsable(OtpChallenge challenge, Instant now) {
		return challenge != null
				&& challenge.getInvalidatedAt() == null
				&& challenge.getVerifiedAt() == null
				&& challenge.getAttemptCount() < settings.maxAttempts()
				&& challenge.getExpiresAt().isAfter(now);
	}

	private boolean matches(OtpChallenge challenge, String code) {
		return cryptography.matches(
				challenge.getOtpHash(),
				cryptography.hashOtp(challenge.getPurpose(), challenge.getChallengeId(), code));
	}

	private long remainingSeconds(Instant until, Instant now) {
		long milliseconds = Duration.between(now, until).toMillis();
		return milliseconds <= 0 ? 0 : (milliseconds + 999) / 1000;
	}

	private String normalizeEmail(String email) {
		return email.trim().toLowerCase(Locale.ROOT);
	}

	private String safeSubject(String subject) {
		return StringUtils.hasText(subject) ? subject.trim() : "unknown";
	}

	private void validateNewPassword(String password) {
		if (!StringUtils.hasText(password)
				|| password.length() < 12
				|| password.getBytes(StandardCharsets.UTF_8).length > 72) {
			throw new IllegalArgumentException(
					"Password must be at least 12 characters and at most 72 UTF-8 bytes");
		}
	}
}
