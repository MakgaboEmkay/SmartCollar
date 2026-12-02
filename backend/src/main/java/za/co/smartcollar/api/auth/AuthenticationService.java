package za.co.smartcollar.api.auth;

import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.UUID;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.auth.dto.UserResponse;
import za.co.smartcollar.api.auth.otp.OtpChallengeIssue;
import za.co.smartcollar.api.auth.otp.OtpChallengeService;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.service.UserService;

@Service
public class AuthenticationService {

	private static final String INVALID_CREDENTIALS = "Invalid email or password";

	private final UserService userService;
	private final PasswordEncoder passwordEncoder;
	private final OtpChallengeService otpChallengeService;
	private final String dummyPasswordHash;

	public AuthenticationService(
			UserService userService,
			PasswordEncoder passwordEncoder,
			OtpChallengeService otpChallengeService) {
		this.userService = userService;
		this.passwordEncoder = passwordEncoder;
		this.otpChallengeService = otpChallengeService;
		this.dummyPasswordHash = passwordEncoder.encode(UUID.randomUUID().toString());
	}

	@Transactional
	public UserResponse register(
			String email, String password, String fullName, String phoneNumber) {
		validateBcryptPassword(password);
		User user = userService.createUser(
				normalizeEmail(email),
				passwordEncoder.encode(password),
				fullName,
				phoneNumber);
		return UserResponse.from(user);
	}

	@Transactional
	public OtpChallengeIssue login(String email, String password, String remoteAddress) {
		String normalizedEmail = normalizeEmail(email);
		otpChallengeService.enforceLoginRateLimits(normalizedEmail, remoteAddress);
		if (!StringUtils.hasText(password)
				|| password.getBytes(StandardCharsets.UTF_8).length > 72) {
			passwordEncoder.matches("invalid", dummyPasswordHash);
			throw new BadCredentialsException(INVALID_CREDENTIALS);
		}
		User user = userService.findByEmail(normalizedEmail).orElse(null);
		if (user == null) {
			passwordEncoder.matches(password, dummyPasswordHash);
			throw new BadCredentialsException(INVALID_CREDENTIALS);
		}
		if (!passwordEncoder.matches(password, user.getPasswordHash())) {
			throw new BadCredentialsException(INVALID_CREDENTIALS);
		}
		return otpChallengeService.beginLoginChallenge(user);
	}

	private String normalizeEmail(String email) {
		if (!StringUtils.hasText(email)) {
			throw new IllegalArgumentException("Email must not be blank");
		}
		return email.trim().toLowerCase(Locale.ROOT);
	}

	private void validateBcryptPassword(String password) {
		if (!StringUtils.hasText(password)) {
			throw new IllegalArgumentException("Password must not be blank");
		}
		if (password.length() < 12 || password.getBytes(StandardCharsets.UTF_8).length > 72) {
			throw new IllegalArgumentException("Password must be at least 12 characters and at most 72 UTF-8 bytes");
		}
	}
}
