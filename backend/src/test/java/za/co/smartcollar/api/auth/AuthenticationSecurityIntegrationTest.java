package za.co.smartcollar.api.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.context.annotation.Import;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.mock.web.MockHttpServletRequest;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.OtpPurpose;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.exception.FarmAccessDeniedException;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_auth_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
@Import(TestOtpEmailConfiguration.class)
class AuthenticationSecurityIntegrationTest {

	private static final String PASSWORD = "correct horse battery staple";

	@Autowired
	private MockMvc mockMvc;

	@Autowired
	private UserRepository userRepository;

	@Autowired
	private PasswordEncoder passwordEncoder;

	@Autowired
	private JwtEncoder jwtEncoder;

	@Autowired
	private FarmService farmService;

	@Autowired
	private FarmAuthorizationService farmAuthorizationService;

	@Autowired
	private TestOtpEmailSender otpEmailSender;

	@Autowired
	private CorsConfigurationSource corsConfigurationSource;

	@Test
	void registersUserAndReturnsOnlySafeProfileFields() throws Exception {
		String email = uniqueEmail();
		MvcResult result = register(email);

		assertThat(result.getResponse().getStatus()).isEqualTo(201);
		String response = result.getResponse().getContentAsString();
		assertThat(response).contains("\"email\":\"" + email + "\"")
				.doesNotContain("passwordHash", "$2a$", "$2b$");
		User user = userRepository.findByEmail(email).orElseThrow();
		assertThat(user.getPasswordHash()).isNotEqualTo(PASSWORD);
		assertThat(passwordEncoder.matches(PASSWORD, user.getPasswordHash())).isTrue();
	}

	@Test
	void duplicateEmailRegistrationIsRejected() throws Exception {
		String email = uniqueEmail();
		register(email);

		mockMvc.perform(post("/api/auth/register")
						.contentType(MediaType.APPLICATION_JSON)
						.content(registrationJson(email)))
				.andExpect(status().isConflict())
				.andExpect(content().string(org.hamcrest.Matchers.containsString(
						"Request conflicts with existing data")));
	}

	@Test
	void loginReturnsPendingChallengeAndOtpVerificationIssuesBearerToken() throws Exception {
		String email = uniqueEmail();
		register(email);

		MvcResult pending = login(email, PASSWORD);
		assertThat(pending.getResponse().getStatus()).isEqualTo(200);
		String pendingResponse = pending.getResponse().getContentAsString();
		assertThat(pendingResponse).contains("\"expiresInSeconds\":300")
				.doesNotContain("accessToken", PASSWORD, "$2a$", "$2b$");
		String challengeId = extractJsonString(pendingResponse, "challengeId");
		String code = otpEmailSender.latestCode(email, OtpPurpose.LOGIN);
		MvcResult result = verifyLoginOtp(challengeId, code);

		assertThat(result.getResponse().getStatus()).isEqualTo(200);
		String response = result.getResponse().getContentAsString();
		assertThat(extractJsonString(response, "accessToken")).isNotBlank();
		assertThat(response).contains("\"tokenType\":\"Bearer\"", "\"expiresIn\":900")
				.doesNotContain("passwordHash", "$2a$", "$2b$");
	}

	@Test
	void incorrectAndUnknownCredentialsHaveTheSameGenericResponse() throws Exception {
		String email = uniqueEmail();
		register(email);

		MvcResult wrongPassword = login(email, "incorrect password");
		MvcResult unknownAccount = login(uniqueEmail(), PASSWORD);

		assertThat(wrongPassword.getResponse().getStatus()).isEqualTo(401);
		assertThat(unknownAccount.getResponse().getStatus()).isEqualTo(401);
		assertThat(wrongPassword.getResponse().getContentAsString())
				.isEqualTo(unknownAccount.getResponse().getContentAsString())
				.contains("Invalid email or password")
				.doesNotContain(email);
	}

	@Test
	void rejectsRegistrationWithPrivilegedRoleField() throws Exception {
		String email = uniqueEmail();
		String json = registrationJson(email).replace(
				"\"fullName\":\"Test User\"",
				"\"fullName\":\"Test User\",\"role\":\"OWNER\"");

		mockMvc.perform(post("/api/auth/register")
						.contentType(MediaType.APPLICATION_JSON)
						.content(json))
				.andExpect(status().isBadRequest());
		assertThat(userRepository.findByEmail(email)).isEmpty();
	}

	@Test
	void validJwtAuthenticatesAndIdentityComesFromItsSubject() throws Exception {
		String email = uniqueEmail();
		register(email);
		User user = userRepository.findByEmail(email).orElseThrow();
		String token = authenticatedToken(email, PASSWORD);

		mockMvc.perform(get("/api/test/identity")
						.param("userId", Long.toString(user.getId() + 1000))
						.header("Authorization", "Bearer " + token))
				.andExpect(status().isOk())
				.andExpect(content().string(user.getId().toString()));
	}

	@Test
	void invalidAndExpiredTokensAreRejected() throws Exception {
		mockMvc.perform(get("/api/test/identity").header("Authorization", "Bearer invalid.token.value"))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get("/api/test/identity").header("Authorization", "Bearer " + expiredToken()))
				.andExpect(status().isUnauthorized());
	}

	@Test
	void protectedEndpointRejectsUnauthenticatedRequest() throws Exception {
		mockMvc.perform(get("/api/test/identity"))
				.andExpect(status().isUnauthorized());
	}

	@Test
	void flutterOriginCanPreflightPasswordRecoveryPost() throws Exception {
		MockHttpServletRequest corsRequest = new MockHttpServletRequest();
		corsRequest.setRequestURI("/api/auth/forgot-password");
		CorsConfiguration corsConfiguration = corsConfigurationSource.getCorsConfiguration(corsRequest);
		assertThat(corsConfiguration).isNotNull();
		assertThat(corsConfiguration.getAllowedOrigins()).contains("http://127.0.0.1:7357");

		MvcResult result = mockMvc.perform(options("/api/auth/forgot-password")
						.header("Origin", "http://127.0.0.1:7357")
						.header("Access-Control-Request-Method", "POST")
						.header("Access-Control-Request-Headers", "content-type"))
				.andReturn();

		assertThat(result.getResponse().getStatus()).isEqualTo(200);
		assertThat(result.getResponse().getHeader("Access-Control-Allow-Origin"))
				.isEqualTo("http://127.0.0.1:7357");
		assertThat(result.getResponse().getHeader("Access-Control-Allow-Methods"))
				.contains("POST");
		assertThat(result.getResponse().getHeader("Access-Control-Allow-Headers"))
				.containsIgnoringCase("content-type");
	}

	@Test
	void healthEndpointIsPublic() throws Exception {
		mockMvc.perform(get("/actuator/health"))
				.andExpect(status().isOk());
	}

	@Test
	void farmAuthorizationStillRequiresDatabaseMembership() {
		User owner = userRepository.saveAndFlush(new User(
				uniqueEmail(), passwordEncoder.encode(PASSWORD), "Farm Owner"));
		Farm farm = farmService.createFarm(owner.getId(), "Auth Test Farm");
		User nonMember = userRepository.saveAndFlush(new User(
				uniqueEmail(), passwordEncoder.encode(PASSWORD), "Non-member"));

		assertThat(farmAuthorizationService.requireAccess(owner.getId(), farm.getId()).getId())
				.isEqualTo(farm.getId());
		assertThrows(FarmAccessDeniedException.class,
				() -> farmAuthorizationService.requireAccess(nonMember.getId(), farm.getId()));
	}

	private MvcResult register(String email) throws Exception {
		return mockMvc.perform(post("/api/auth/register")
						.contentType(MediaType.APPLICATION_JSON)
						.content(registrationJson(email)))
				.andReturn();
	}

	private MvcResult login(String email, String password) throws Exception {
		return mockMvc.perform(post("/api/auth/login")
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"email\":\"" + email + "\",\"password\":\"" + password + "\"}"))
				.andReturn();
	}

	private MvcResult verifyLoginOtp(String challengeId, String code) throws Exception {
		return mockMvc.perform(post("/api/auth/verify-otp")
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"challengeId\":\"" + challengeId + "\",\"code\":\"" + code + "\"}"))
				.andReturn();
	}

	private String authenticatedToken(String email, String password) throws Exception {
		MvcResult pending = login(email, password);
		String challengeId = extractJsonString(pending.getResponse().getContentAsString(), "challengeId");
		String code = otpEmailSender.latestCode(email, OtpPurpose.LOGIN);
		MvcResult verified = verifyLoginOtp(challengeId, code);
		return extractJsonString(verified.getResponse().getContentAsString(), "accessToken");
	}

	private String registrationJson(String email) {
		return "{\"email\":\"" + email + "\",\"password\":\"" + PASSWORD
				+ "\",\"fullName\":\"Test User\"}";
	}

	private String uniqueEmail() {
		return UUID.randomUUID() + "@example.test";
	}

	private String expiredToken() {
		Instant issuedAt = Instant.now().minusSeconds(120);
		JwtClaimsSet claims = JwtClaimsSet.builder()
				.issuer("smartcollar-test")
				.subject("1")
				.issuedAt(issuedAt)
				.expiresAt(issuedAt.plusSeconds(1))
				.build();
		return jwtEncoder.encode(JwtEncoderParameters.from(
				JwsHeader.with(MacAlgorithm.HS256).type("JWT").build(), claims)).getTokenValue();
	}

	private String extractJsonString(String json, String property) {
		Matcher matcher = Pattern.compile("\"" + Pattern.quote(property) + "\":\"([^\"]+)\"").matcher(json);
		assertThat(matcher.find()).isTrue();
		return matcher.group(1);
	}
}
