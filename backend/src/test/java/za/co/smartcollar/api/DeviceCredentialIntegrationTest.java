package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.result.MockMvcResultMatchers;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmMemberService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;
import za.co.smartcollar.api.device.DevicePrincipal;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_device_credentials_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
@Import(DeviceCredentialIntegrationTest.DeviceAuthenticationProbeController.class)
@Transactional
class DeviceCredentialIntegrationTest {

	private static final String DEVICE_AUTH_SCHEME = "Device ";
	private static final String DEVICE_PROBE_PATH = "/api/device/test-auth";

	@Autowired
	private MockMvc mockMvc;

	@Autowired
	private UserService userService;

	@Autowired
	private FarmService farmService;

	@Autowired
	private FarmMemberService farmMemberService;

	@Autowired
	private CollarService collarService;

	@Autowired
	private CollarRepository collarRepository;

	@Autowired
	private JwtTokenService jwtTokenService;

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Test
	void provisionsHashBackedCredentialAndAuthenticatesOnlyItsCollar() throws Exception {
		FarmOwner owner = createFarmOwner();
		Collar collar = createCollar(owner);
		Credential credential = provision(owner.user(), owner.farm(), collar, "{}");

		assertThat(credential.credentialId()).isNotBlank();
		assertThat(credential.value()).startsWith(credential.credentialId() + ".");
		byte[] storedHash = jdbcTemplate.queryForObject(
				"SELECT credential_hash FROM device_credentials WHERE credential_id = ?",
				byte[].class,
				credential.credentialId());
		assertThat(storedHash).containsExactly(MessageDigest.getInstance("SHA-256")
				.digest(Base64.getUrlDecoder().decode(
						credential.value().substring(credential.value().indexOf('.') + 1))));

		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + credential.value())
						.param("collarId", "999999"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.collarId").value(collar.getId()))
				.andExpect(jsonPath("$.farmId").value(owner.farm().getId()));

		mockMvc.perform(get("/api/farms/{farmId}", owner.farm().getId())
						.header("Authorization", DEVICE_AUTH_SCHEME + credential.value()))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", "Bearer " + credential.value()))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get("/api/farms/{farmId}", owner.farm().getId())
						.header("Authorization", owner.authorizationHeader()))
				.andExpect(status().isOk());
	}

	@Test
	void onlyOwnersAndAdminsCanProvisionOrRevoke() throws Exception {
		FarmOwner owner = createFarmOwner();
		User admin = addFarmMember(owner, "ADMIN");
		User staff = addFarmMember(owner, "STAFF");
		User viewer = addFarmMember(owner, "VIEWER");
		Collar collar = createCollar(owner);
		Credential ownerCredential = provision(owner.user(), owner.farm(), collar, "{}");
		Credential adminCredential = provision(admin, owner.farm(), collar, "{}");

		assertProvisionForbidden(staff, owner.farm(), collar);
		assertProvisionForbidden(viewer, owner.farm(), collar);
		assertRevokeForbidden(staff, owner.farm(), collar, ownerCredential.credentialId());
		assertRevokeForbidden(viewer, owner.farm(), collar, ownerCredential.credentialId());

		mockMvc.perform(delete(credentialPath(owner.farm(), collar, ownerCredential))
						.header("Authorization", bearer(admin)))
				.andExpect(status().isNoContent());
		mockMvc.perform(delete(credentialPath(owner.farm(), collar, adminCredential))
						.header("Authorization", owner.authorizationHeader()))
				.andExpect(status().isNoContent());
	}

	@Test
	void rejectsInvalidExpiredRevokedAndInactiveDeviceCredentials() throws Exception {
		FarmOwner owner = createFarmOwner();
		Collar collar = createCollar(owner);
		Instant expiry = Instant.now().plusSeconds(2);
		Credential credential = provision(
				owner.user(), owner.farm(), collar, "{\"expiresAt\":\"" + expiry + "\"}");

		mockMvc.perform(get(DEVICE_PROBE_PATH).header("Authorization", DEVICE_AUTH_SCHEME + "invalid"))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + credential.value() + "wrong"))
				.andExpect(status().isUnauthorized());
		assertDeviceCredentialWorks(credential);

		Thread.sleep(2200);
		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + credential.value()))
				.andExpect(status().isUnauthorized());

		Credential revocable = provision(owner.user(), owner.farm(), collar, "{}");
		mockMvc.perform(delete(credentialPath(owner.farm(), collar, revocable))
						.header("Authorization", owner.authorizationHeader()))
				.andExpect(status().isNoContent());
		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + revocable.value()))
				.andExpect(status().isUnauthorized());

		Credential inactiveCollarCredential = provision(owner.user(), owner.farm(), collar, "{}");
		Collar persistedCollar = collarRepository.findById(collar.getId()).orElseThrow();
		persistedCollar.setActive(false);
		collarRepository.saveAndFlush(persistedCollar);
		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + inactiveCollarCredential.value()))
				.andExpect(status().isUnauthorized());
	}

	@Test
	void rotatesCredentialsAndDoesNotReturnPlaintextOnOtherOperations() throws Exception {
		FarmOwner owner = createFarmOwner();
		Collar collar = createCollar(owner);
		Credential oldCredential = provision(owner.user(), owner.farm(), collar, "{}");

		MvcResult rotation = mockMvc.perform(post(credentialPath(owner.farm(), collar))
						.header("Authorization", owner.authorizationHeader())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"rotateCredentialId\":\"" + oldCredential.credentialId() + "\"}"))
				.andExpect(status().isCreated())
				.andReturn();
		Credential newCredential = credentialFrom(rotation);

		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + oldCredential.value()))
				.andExpect(status().isUnauthorized());
		assertDeviceCredentialWorks(newCredential);

		MvcResult revoked = mockMvc.perform(delete(credentialPath(owner.farm(), collar, newCredential))
						.header("Authorization", owner.authorizationHeader()))
				.andExpect(status().isNoContent())
				.andReturn();
		assertThat(revoked.getResponse().getContentAsString()).isEmpty();
		assertThat(revoked.getResponse().getHeader("Cache-Control")).isEqualTo("no-store");
	}

	@Test
	void farmMembershipAndCollarScopePreventCrossFarmCredentialManagement() throws Exception {
		FarmOwner firstOwner = createFarmOwner();
		FarmOwner otherOwner = createFarmOwner();
		Collar firstCollar = createCollar(firstOwner);
		Credential credential = provision(firstOwner.user(), firstOwner.farm(), firstCollar, "{}");

		assertProvisionForbidden(otherOwner.user(), firstOwner.farm(), firstCollar);
		mockMvc.perform(delete(credentialPath(otherOwner.farm(), firstCollar, credential))
						.header("Authorization", otherOwner.authorizationHeader()))
				.andExpect(status().isNotFound());
		mockMvc.perform(delete(credentialPath(firstOwner.farm(), firstCollar, credential))
						.header("Authorization", otherOwner.authorizationHeader()))
				.andExpect(status().isForbidden());

		Farm foreignFarm = otherOwner.farm();
		assertThat(foreignFarm.getId()).isNotEqualTo(firstOwner.farm().getId());
	}

	private FarmOwner createFarmOwner() {
		String suffix = UUID.randomUUID().toString();
		User user = userService.createUser(suffix + "@example.test", "test-password-hash", "Device Test Owner");
		Farm farm = farmService.createFarm(user.getId(), "Device Farm " + suffix);
		return new FarmOwner(user, farm, bearer(user));
	}

	private User addFarmMember(FarmOwner owner, String role) {
		String suffix = UUID.randomUUID().toString();
		User user = userService.createUser(suffix + "@example.test", "test-password-hash", "Device Test " + role);
		farmMemberService.addMember(owner.user().getId(), owner.farm().getId(), user.getId(), role);
		return user;
	}

	private Collar createCollar(FarmOwner owner) {
		return collarService.createCollar(
				owner.user().getId(),
				owner.farm().getId(),
				null,
				"PHYSICAL",
				"serial-" + UUID.randomUUID(),
				"Device test collar");
	}

	private Credential provision(User user, Farm farm, Collar collar, String body) throws Exception {
		MvcResult result = mockMvc.perform(post(credentialPath(farm, collar))
						.header("Authorization", bearer(user))
						.contentType(MediaType.APPLICATION_JSON)
						.content(body))
				.andExpect(status().isCreated())
				.andExpect(MockMvcResultMatchers.header().string("Cache-Control", "no-store"))
				.andExpect(jsonPath("$.credential").isNotEmpty())
				.andExpect(jsonPath("$.credentialHash").doesNotExist())
				.andReturn();
		return credentialFrom(result);
	}

	private Credential credentialFrom(MvcResult result) throws Exception {
		String json = result.getResponse().getContentAsString();
		return new Credential(jsonString(json, "credentialId"), jsonString(json, "credential"));
	}

	private String jsonString(String json, String property) {
		Matcher matcher = Pattern.compile("\"" + Pattern.quote(property) + "\":\"([^\"]+)\"").matcher(json);
		assertThat(matcher.find()).as("JSON property %s is present", property).isTrue();
		return matcher.group(1);
	}

	private void assertDeviceCredentialWorks(Credential credential) throws Exception {
		mockMvc.perform(get(DEVICE_PROBE_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + credential.value()))
				.andExpect(status().isOk());
	}

	private void assertProvisionForbidden(User user, Farm farm, Collar collar) throws Exception {
		mockMvc.perform(post(credentialPath(farm, collar))
						.header("Authorization", bearer(user))
						.contentType(MediaType.APPLICATION_JSON)
						.content("{}"))
				.andExpect(status().isForbidden());
	}

	private void assertRevokeForbidden(User user, Farm farm, Collar collar, String credentialId)
			throws Exception {
		mockMvc.perform(delete(credentialPath(farm, collar, credentialId))
						.header("Authorization", bearer(user)))
				.andExpect(status().isForbidden());
	}

	private String credentialPath(Farm farm, Collar collar) {
		return "/api/farms/" + farm.getId() + "/collars/" + collar.getId() + "/device-credentials";
	}

	private String credentialPath(Farm farm, Collar collar, Credential credential) {
		return credentialPath(farm, collar, credential.credentialId());
	}

	private String credentialPath(Farm farm, Collar collar, String credentialId) {
		return credentialPath(farm, collar) + "/" + credentialId;
	}

	private String bearer(User user) {
		return "Bearer " + jwtTokenService.issueAccessToken(user).value();
	}

	private record FarmOwner(User user, Farm farm, String authorizationHeader) {
	}

	private record Credential(String credentialId, String value) {
	}

	@RestController
	static class DeviceAuthenticationProbeController {

		@GetMapping(DEVICE_PROBE_PATH)
		DeviceProbeResponse identify(@AuthenticationPrincipal DevicePrincipal principal) {
			return new DeviceProbeResponse(principal.credentialId(), principal.collarId(), principal.farmId());
		}
	}

	private record DeviceProbeResponse(String credentialId, Long collarId, Long farmId) {
	}
}
