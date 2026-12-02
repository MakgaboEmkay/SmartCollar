package za.co.smartcollar.api.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.sql.Timestamp;
import java.time.Duration;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import za.co.smartcollar.api.auth.otp.OtpCryptography;
import za.co.smartcollar.api.auth.otp.OtpRateLimiter;
import za.co.smartcollar.api.entity.OtpPurpose;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.UserRepository;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_otp_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
@Import(TestOtpEmailConfiguration.class)
class OtpAuthenticationIntegrationTest {

	private static final String PASSWORD = "correct horse battery staple";
	private static final String NEW_PASSWORD = "another correct horse battery";

	@Autowired
	private MockMvc mockMvc;

	@Autowired
	private TestOtpEmailSender otpEmailSender;

	@Autowired
	private UserRepository userRepository;

	@Autowired
	private PasswordEncoder passwordEncoder;

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Autowired
	private OtpRateLimiter otpRateLimiter;

	@Autowired
	private OtpCryptography otpCryptography;

	@BeforeEach
	void clearCapturedEmails() {
		otpEmailSender.clear();
	}

	@Test
	void loginOtpIsHashedAndCannotBeReused() throws Exception {
		String email = createUser();
		MvcResult pending = login(email, PASSWORD);
		assertThat(pending.getResponse().getStatus()).isEqualTo(200);
		String challengeId = extract(pending.getResponse().getContentAsString(), "challengeId");
		String code = otpEmailSender.latestCode(email, OtpPurpose.LOGIN);
		assertThat(pending.getResponse().getContentAsString()).doesNotContain(code);
		byte[] storedHash = jdbcTemplate.queryForObject(
				"SELECT otp_hash FROM auth_otp_challenges WHERE challenge_id = ?",
				byte[].class,
				challengeId);
		assertThat(new String(storedHash)).isNotEqualTo(code);

		assertThat(verifyLogin(challengeId, code).getResponse().getStatus()).isEqualTo(200);
		assertThat(verifyLogin(challengeId, code).getResponse().getStatus()).isEqualTo(401);
	}

	@Test
	void incorrectOtpAttemptsAreLimitedToFive() throws Exception {
		String email = createUser();
		String challengeId = extract(login(email, PASSWORD).getResponse().getContentAsString(), "challengeId");
		String actualCode = otpEmailSender.latestCode(email, OtpPurpose.LOGIN);
		String wrongCode = actualCode.equals("000000") ? "000001" : "000000";

		for (int attempt = 0; attempt < 5; attempt++) {
			assertThat(verifyLogin(challengeId, wrongCode).getResponse().getStatus()).isEqualTo(401);
		}
		assertThat(verifyLogin(challengeId, actualCode).getResponse().getStatus()).isEqualTo(401);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT attempt_count FROM auth_otp_challenges WHERE challenge_id = ?",
				Integer.class,
				challengeId)).isEqualTo(5);
	}

	@Test
	void expiredOtpIsRejected() throws Exception {
		String email = createUser();
		String challengeId = extract(login(email, PASSWORD).getResponse().getContentAsString(), "challengeId");
		jdbcTemplate.update(
				"UPDATE auth_otp_challenges SET created_at = ?, expires_at = ? WHERE challenge_id = ?",
				Timestamp.from(java.time.Instant.now().minusSeconds(120)),
				Timestamp.from(java.time.Instant.now().minusSeconds(60)),
				challengeId);

		assertThat(verifyLogin(
				challengeId, otpEmailSender.latestCode(email, OtpPurpose.LOGIN)).getResponse().getStatus())
				.isEqualTo(401);
	}

	@Test
	void resendHonorsCooldownAndDoesNotSendAnotherEmail() throws Exception {
		String email = createUser();
		String challengeId = extract(login(email, PASSWORD).getResponse().getContentAsString(), "challengeId");
		assertThat(otpEmailSender.count(email, OtpPurpose.LOGIN)).isEqualTo(1);

		MvcResult resend = mockMvc.perform(post("/api/auth/resend-otp")
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"challengeId\":\"" + challengeId + "\"}"))
				.andReturn();

		assertThat(resend.getResponse().getStatus()).isEqualTo(200);
		assertThat(resend.getResponse().getContentAsString()).contains("\"resendAfterSeconds\":60");
		assertThat(otpEmailSender.count(email, OtpPurpose.LOGIN)).isEqualTo(1);
	}

	@Test
	void rateLimitsAreAppliedWithoutPersistingAccountOrIpValues() {
		assertThat(otpRateLimiter.allow("test-scope", "opaque-subject", 1, Duration.ofMinutes(1)))
				.isTrue();
		assertThat(otpRateLimiter.allow("test-scope", "opaque-subject", 1, Duration.ofMinutes(1)))
				.isFalse();
		String expectedKey = otpCryptography.hashRateLimitKey("test-scope", "opaque-subject");
		String storedKey = jdbcTemplate.queryForObject(
				"SELECT scope_hash FROM auth_otp_rate_limits WHERE scope_hash = ?",
				String.class,
				expectedKey);
		assertThat(storedKey).isEqualTo(expectedKey).hasSize(64).isNotEqualTo("opaque-subject");
	}

	@Test
	void passwordRecoveryDoesNotRevealWhetherEmailExists() throws Exception {
		String email = createUser();
		MvcResult known = forgotPassword(email);
		MvcResult unknown = forgotPassword(uniqueEmail());

		assertThat(known.getResponse().getStatus()).isEqualTo(202);
		assertThat(unknown.getResponse().getStatus()).isEqualTo(202);
		assertThat(known.getResponse().getContentAsString()).contains("\"expiresInSeconds\":300");
		assertThat(unknown.getResponse().getContentAsString()).contains("\"expiresInSeconds\":300");
		assertThat(otpEmailSender.count(email, OtpPurpose.PASSWORD_RESET)).isEqualTo(1);
	}

	@Test
	void loginAndPasswordRecoveryUseSeparateOtpChallenges() throws Exception {
		String email = createUser();
		String loginChallengeId = extract(login(email, PASSWORD).getResponse().getContentAsString(), "challengeId");
		String loginCode = otpEmailSender.latestCode(email, OtpPurpose.LOGIN);
		String recoveryChallengeId = extract(forgotPassword(email).getResponse().getContentAsString(), "challengeId");
		String recoveryCode = otpEmailSender.latestCode(email, OtpPurpose.PASSWORD_RESET);

		assertThat(verifyPasswordResetOtp(recoveryChallengeId, loginCode).getResponse().getStatus())
				.isEqualTo(401);
		assertThat(verifyPasswordResetOtp(recoveryChallengeId, recoveryCode).getResponse().getStatus())
				.isEqualTo(200);
		assertThat(verifyLogin(loginChallengeId, loginCode).getResponse().getStatus())
				.isEqualTo(200);
	}

	@Test
	void passwordCannotBeChangedUntilResetOtpIsVerified() throws Exception {
		String email = createUser();
		String challengeId = extract(forgotPassword(email).getResponse().getContentAsString(), "challengeId");
		User user = userRepository.findByEmail(email).orElseThrow();
		String originalHash = user.getPasswordHash();

		mockMvc.perform(post("/api/auth/reset-password")
						.contentType(MediaType.APPLICATION_JSON)
						.content(resetJson(challengeId, "not-a-reset-token", NEW_PASSWORD)))
				.andExpect(status().isUnauthorized());

		assertThat(userRepository.findById(user.getId()).orElseThrow().getPasswordHash()).isEqualTo(originalHash);
	}

	@Test
	void verifiedRecoveryChangesPasswordAndInvalidatesResetAuthorization() throws Exception {
		String email = createUser();
		String challengeId = extract(forgotPassword(email).getResponse().getContentAsString(), "challengeId");
		String code = otpEmailSender.latestCode(email, OtpPurpose.PASSWORD_RESET);
		MvcResult verified = mockMvc.perform(post("/api/auth/verify-password-reset-otp")
						.contentType(MediaType.APPLICATION_JSON)
						.content(otpJson(challengeId, code)))
				.andReturn();
		assertThat(verified.getResponse().getStatus()).isEqualTo(200);
		String resetToken = extract(verified.getResponse().getContentAsString(), "resetToken");
		assertThat(verified.getResponse().getContentAsString()).doesNotContain(code);

		mockMvc.perform(post("/api/auth/reset-password")
						.contentType(MediaType.APPLICATION_JSON)
						.content(resetJson(challengeId, resetToken, NEW_PASSWORD)))
				.andExpect(status().isNoContent());
		mockMvc.perform(post("/api/auth/reset-password")
						.contentType(MediaType.APPLICATION_JSON)
						.content(resetJson(challengeId, resetToken, NEW_PASSWORD)))
				.andExpect(status().isUnauthorized());

		User user = userRepository.findByEmail(email).orElseThrow();
		assertThat(passwordEncoder.matches(NEW_PASSWORD, user.getPasswordHash())).isTrue();
		assertThat(passwordEncoder.matches(PASSWORD, user.getPasswordHash())).isFalse();
		assertThat(login(email, PASSWORD).getResponse().getStatus()).isEqualTo(401);

		MvcResult pending = login(email, NEW_PASSWORD);
		String loginChallengeId = extract(pending.getResponse().getContentAsString(), "challengeId");
		assertThat(verifyLogin(loginChallengeId, otpEmailSender.latestCode(email, OtpPurpose.LOGIN))
				.getResponse().getStatus()).isEqualTo(200);
	}

	private String createUser() {
		String email = uniqueEmail();
		userRepository.saveAndFlush(new User(email, passwordEncoder.encode(PASSWORD), "OTP Test User"));
		return email;
	}

	private MvcResult login(String email, String password) throws Exception {
		return mockMvc.perform(post("/api/auth/login")
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"email\":\"" + email + "\",\"password\":\"" + password + "\"}"))
				.andReturn();
	}

	private MvcResult verifyLogin(String challengeId, String code) throws Exception {
		return mockMvc.perform(post("/api/auth/verify-otp")
						.contentType(MediaType.APPLICATION_JSON)
						.content(otpJson(challengeId, code)))
				.andReturn();
	}

	private MvcResult forgotPassword(String email) throws Exception {
		return mockMvc.perform(post("/api/auth/forgot-password")
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"email\":\"" + email + "\"}"))
				.andReturn();
	}

	private MvcResult verifyPasswordResetOtp(String challengeId, String code) throws Exception {
		return mockMvc.perform(post("/api/auth/verify-password-reset-otp")
						.contentType(MediaType.APPLICATION_JSON)
						.content(otpJson(challengeId, code)))
				.andReturn();
	}

	private String otpJson(String challengeId, String code) {
		return "{\"challengeId\":\"" + challengeId + "\",\"code\":\"" + code + "\"}";
	}

	private String resetJson(String challengeId, String resetToken, String password) {
		return "{\"challengeId\":\"" + challengeId + "\",\"resetToken\":\"" + resetToken
				+ "\",\"newPassword\":\"" + password + "\"}";
	}

	private String uniqueEmail() {
		return UUID.randomUUID() + "@example.test";
	}

	private String extract(String json, String property) {
		Matcher matcher = Pattern.compile("\"" + Pattern.quote(property) + "\":\"([^\"]+)\"").matcher(json);
		assertThat(matcher.find()).isTrue();
		return matcher.group(1);
	}
}
