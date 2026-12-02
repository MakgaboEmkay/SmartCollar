package za.co.smartcollar.api.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.AnimalService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmMemberService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.SensorService;
import za.co.smartcollar.api.service.UserService;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_rest_api_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
class RestApiControllerIntegrationTest {

	private static final String BEARER = "Bearer ";

	@Autowired
	private MockMvc mockMvc;

	@Autowired
	private UserService userService;

	@Autowired
	private UserRepository userRepository;

	@Autowired
	private FarmService farmService;

	@Autowired
	private FarmMemberService farmMemberService;

	@Autowired
	private AnimalService animalService;

	@Autowired
	private CollarService collarService;

	@Autowired
	private SensorService sensorService;

	@Autowired
	private FarmMemberRepository farmMemberRepository;

	@Autowired
	private AnimalRepository animalRepository;

	@Autowired
	private CollarRepository collarRepository;

	@Autowired
	private PasswordEncoder passwordEncoder;

	@Autowired
	private JwtTokenService jwtTokenService;

	@Test
	void protectedEndpointsReturnConsistentUnauthorizedProblem() throws Exception {
		mockMvc.perform(get("/api/farms"))
				.andExpect(status().isUnauthorized())
				.andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"status\":401")));
	}

	@Test
	void farmCreationUsesJwtIdentityAndFarmCrudIsAuthorized() throws Exception {
		TestUser owner = createUser();
		TestUser forgedOwner = createUser();
		String createJson = "{\"name\":\"API Farm\",\"ownerUserId\":" + forgedOwner.user().getId() + "}";

		MvcResult created = mockMvc.perform(post("/api/farms")
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content(createJson))
				.andExpect(status().isCreated())
				.andReturn();

		Long farmId = numberProperty(created.getResponse().getContentAsString(), "id");
		assertThat(farmMemberRepository.existsByFarm_IdAndUser_Id(farmId, owner.user().getId())).isTrue();
		assertThat(farmMemberRepository.existsByFarm_IdAndUser_Id(farmId, forgedOwner.user().getId())).isFalse();
		assertThat(created.getResponse().getContentAsString()).doesNotContain("ownerUserId");

		mockMvc.perform(get("/api/farms/{farmId}", farmId).header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"name\":\"API Farm\"")));
		mockMvc.perform(put("/api/farms/{farmId}", farmId)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"name\":\"Updated Farm\",\"description\":\"North field\"}"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"description\":\"North field\"")));
		mockMvc.perform(get("/api/farms").header("Authorization", owner.token())
						.param("page", "0").param("size", "10"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"totalElements\":1")));
	}

	@Test
	void farmMembershipsUseDatabaseRolesAndEnforceManagerPermissions() throws Exception {
		TestUser owner = createUser();
		TestUser staff = createUser();
		TestUser viewer = createUser();
		Farm farm = farmService.createFarm(owner.user().getId(), "Membership API Farm");
		String farmMembers = "/api/farms/" + farm.getId() + "/members";

		mockMvc.perform(post(farmMembers)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"userId\":" + staff.user().getId() + ",\"role\":\"STAFF\"}"))
				.andExpect(status().isCreated())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"role\":\"STAFF\"")));
		mockMvc.perform(put("/api/farms/{farmId}", farm.getId())
						.header("Authorization", staff.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"name\":\"Unauthorized update\"}"))
				.andExpect(status().isForbidden());
		mockMvc.perform(post(farmMembers)
						.header("Authorization", staff.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"userId\":" + viewer.user().getId() + ",\"role\":\"VIEWER\"}"))
				.andExpect(status().isForbidden());

		mockMvc.perform(get(farmMembers).header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"totalElements\":2")))
				.andExpect(content().string(org.hamcrest.Matchers.not(
						org.hamcrest.Matchers.containsString("passwordHash"))));
		mockMvc.perform(get(farmMembers + "/" + staff.user().getId())
						.header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"fullName\":\"API Test User\"")));
		mockMvc.perform(put(farmMembers + "/" + staff.user().getId())
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"role\":\"VIEWER\"}"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"role\":\"VIEWER\"")));
		mockMvc.perform(delete(farmMembers + "/" + staff.user().getId())
						.header("Authorization", owner.token()))
				.andExpect(status().isNoContent());
	}

	@Test
	void farmAndResourceAccessCannotBeCrossedByChangingIdentifiers() throws Exception {
		TestUser owner = createUser();
		TestUser other = createUser();
		Farm farm = farmService.createFarm(owner.user().getId(), "Private API Farm");
		Farm otherFarm = farmService.createFarm(other.user().getId(), "Other API Farm");
		Animal animal = animalService.createAnimal(
				other.user().getId(), otherFarm.getId(), "Private cow", "CATTLE", "private-tag");

		mockMvc.perform(get("/api/farms/{farmId}", farm.getId()).header("Authorization", other.token()))
				.andExpect(status().isForbidden());
		mockMvc.perform(get("/api/farms/{farmId}/animals/{animalId}", farm.getId(), animal.getId())
						.header("Authorization", owner.token()))
				.andExpect(status().isNotFound());
		mockMvc.perform(get("/api/farms/{farmId}/animals/{animalId}", otherFarm.getId(), animal.getId())
						.header("Authorization", owner.token()))
				.andExpect(status().isForbidden());
	}

	@Test
	void animalEndpointsValidatePageInputsAndProtectDependentData() throws Exception {
		TestUser owner = createUser();
		Farm farm = farmService.createFarm(owner.user().getId(), "Animal API Farm");
		String animals = "/api/farms/" + farm.getId() + "/animals";

		MvcResult result = mockMvc.perform(post(animals)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content(animalJson("Daisy", "tag-api-1")))
				.andExpect(status().isCreated())
				.andReturn();
		Long animalId = numberProperty(result.getResponse().getContentAsString(), "id");
		assertThat(result.getResponse().getContentAsString()).doesNotContain("passwordHash", "collars");
		mockMvc.perform(get(animals).header("Authorization", owner.token()).param("size", "101"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(post(animals)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content(animalJson("Duplicate", "tag-api-1")))
				.andExpect(status().isConflict());
		mockMvc.perform(put(animals + "/" + animalId)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content(animalJson("Daisy Updated", "tag-api-1")))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"name\":\"Daisy Updated\"")));
		mockMvc.perform(get(animals + "/" + animalId).header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"tagIdentifier\":\"tag-api-1\"")));
		mockMvc.perform(get(animals).header("Authorization", owner.token()).param("size", "10"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"totalElements\":1")));

		Collar collar = collarService.createCollar(
				owner.user().getId(), farm.getId(), animalId, "SIMULATED", "collar-dependency", "Daisy collar");
		mockMvc.perform(delete(animals + "/" + animalId).header("Authorization", owner.token()))
				.andExpect(status().isConflict());
		org.assertj.core.api.Assertions.assertThatThrownBy(
						() -> collarService.deleteCollar(owner.user().getId(), farm.getId(), collar.getId()))
				.isInstanceOf(za.co.smartcollar.api.service.exception.ResourceConflictException.class);
		assertThat(collarRepository.findById(collar.getId())).isPresent();
		assertThat(animalRepository.findById(animalId)).isPresent();
	}

	@Test
	void collarAndSensorEndpointsEnforceFarmAssignmentsAndDependencyRules() throws Exception {
		TestUser owner = createUser();
		TestUser other = createUser();
		Farm farm = farmService.createFarm(owner.user().getId(), "Collar API Farm");
		Farm otherFarm = farmService.createFarm(other.user().getId(), "Other Collar API Farm");
		Animal animal = animalService.createAnimal(
				owner.user().getId(), farm.getId(), "API sheep", "SHEEP", "api-sheep-1");
		Animal otherAnimal = animalService.createAnimal(
				other.user().getId(), otherFarm.getId(), "Other sheep", "SHEEP", "api-sheep-2");
		String collars = "/api/farms/" + farm.getId() + "/collars";
		Collar foreignCollar = collarService.createCollar(
				other.user().getId(), otherFarm.getId(), null, "PHYSICAL", "foreign-collar", "Foreign collar");

		mockMvc.perform(post(collars)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"animalId\":" + otherAnimal.getId()
								+ ",\"collarType\":\"SIMULATED\",\"name\":\"Bad assignment\"}"))
				.andExpect(status().isNotFound());

		MvcResult collarResult = mockMvc.perform(post(collars)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"animalId\":" + animal.getId()
								+ ",\"collarType\":\"SIMULATED\",\"deviceIdentifier\":\"api-collar-1\"}"))
				.andExpect(status().isCreated())
				.andReturn();
		Long collarId = numberProperty(collarResult.getResponse().getContentAsString(), "id");
		mockMvc.perform(put(collars + "/" + foreignCollar.getId())
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"collarType\":\"PHYSICAL\",\"active\":true}"))
				.andExpect(status().isNotFound());
		mockMvc.perform(get(collars + "/" + collarId).header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"animalId\":" + animal.getId())));
		mockMvc.perform(put(collars + "/" + collarId)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"animalId\":" + animal.getId()
								+ ",\"collarType\":\"SIMULATED\",\"deviceIdentifier\":\"api-collar-1\","
								+ "\"name\":\"Updated collar\",\"active\":false}"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"active\":false")));
		mockMvc.perform(get(collars).header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"totalElements\":1")));
		String sensors = "/api/farms/" + farm.getId() + "/collars/" + collarId + "/sensors";

		mockMvc.perform(post("/api/farms/" + farm.getId() + "/collars/" + collarService.createCollar(
								other.user().getId(), otherFarm.getId(), null, "PHYSICAL", "other-collar", null).getId()
								+ "/sensors")
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"sensorKey\":\"temp\",\"sensorType\":\"TEMPERATURE\"}"))
				.andExpect(status().isNotFound());

		MvcResult sensorResult = mockMvc.perform(post(sensors)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"sensorKey\":\"temp\",\"sensorType\":\"TEMPERATURE\",\"unit\":\"C\"}"))
				.andExpect(status().isCreated())
				.andReturn();
		Long sensorId = numberProperty(sensorResult.getResponse().getContentAsString(), "id");
		assertThat(sensorResult.getResponse().getContentAsString()).doesNotContain("passwordHash");
		mockMvc.perform(get(sensors).header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"totalElements\":1")));
		mockMvc.perform(get("/api/farms/" + farm.getId() + "/sensors/" + sensorId)
						.header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"sensorKey\":\"temp\"")));
		mockMvc.perform(get("/api/farms/" + farm.getId() + "/sensors")
						.header("Authorization", owner.token()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"totalElements\":1")));
		mockMvc.perform(put("/api/farms/" + farm.getId() + "/sensors/" + sensorId)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"collarId\":" + collarId
								+ ",\"sensorKey\":\"temp\",\"sensorType\":\"TEMPERATURE\","
								+ "\"unit\":\"C\",\"enabled\":false}"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"enabled\":false")));
		mockMvc.perform(put("/api/farms/" + farm.getId() + "/sensors/" + sensorId)
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"collarId\":" + foreignCollar.getId()
								+ ",\"sensorKey\":\"temp\",\"sensorType\":\"TEMPERATURE\","
								+ "\"unit\":\"C\",\"enabled\":true}"))
				.andExpect(status().isNotFound());
		mockMvc.perform(delete(collars + "/" + collarId).header("Authorization", owner.token()))
				.andExpect(status().isConflict());
		mockMvc.perform(delete("/api/farms/" + farm.getId() + "/sensors/" + sensorId)
						.header("Authorization", owner.token()))
				.andExpect(status().isNoContent());
		mockMvc.perform(delete(collars + "/" + collarId).header("Authorization", owner.token()))
				.andExpect(status().isConflict());
		assertThat(collarRepository.findById(collarId)).isPresent();
	}

	@Test
	void profileCanOnlyReadAndUpdateTheJwtUser() throws Exception {
		TestUser current = createUser();
		TestUser other = createUser();

		mockMvc.perform(get("/api/users/me").header("Authorization", current.token())
						.param("userId", other.user().getId().toString()))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString(current.user().getEmail())))
				.andExpect(content().string(org.hamcrest.Matchers.not(
						org.hamcrest.Matchers.containsString("passwordHash"))));
		mockMvc.perform(put("/api/users/me").header("Authorization", current.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"fullName\":\"Updated Person\",\"phoneNumber\":\"555-0101\","
								+ "\"userId\":" + other.user().getId() + "}"))
				.andExpect(status().isOk())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("\"fullName\":\"Updated Person\"")));
		assertThat(userRepository.findById(current.user().getId()).orElseThrow().getFullName())
				.isEqualTo("Updated Person");
		assertThat(userRepository.findById(other.user().getId()).orElseThrow().getFullName())
				.isEqualTo(other.user().getFullName());
	}

	@Test
	void invalidBodiesAndMissingResourcesHaveConsistentResponses() throws Exception {
		TestUser owner = createUser();
		Farm farm = farmService.createFarm(owner.user().getId(), "Validation API Farm");

		mockMvc.perform(post("/api/farms")
						.header("Authorization", owner.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"name\":\" \"}"))
				.andExpect(status().isBadRequest())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("Request validation failed")));
		mockMvc.perform(get("/api/farms/{farmId}/animals/{animalId}", farm.getId(), 999999)
						.header("Authorization", owner.token()))
				.andExpect(status().isNotFound())
				.andExpect(content().string(org.hamcrest.Matchers.containsString("Resource not found")));
		mockMvc.perform(get("/api/farms").header("Authorization", owner.token()).param("page", "-1"))
				.andExpect(status().isBadRequest());
	}

	private TestUser createUser() {
		String email = UUID.randomUUID() + "@example.test";
		User user = userService.createUser(
				email,
				passwordEncoder.encode("long-enough-test-password"),
				"API Test User");
		String token = jwtTokenService.issueAccessToken(user).value();
		return new TestUser(user, BEARER + token);
	}

	private String animalJson(String name, String tagIdentifier) {
		return "{\"name\":\"" + name + "\",\"species\":\"CATTLE\",\"tagIdentifier\":\""
				+ tagIdentifier + "\",\"breed\":\"Hereford\",\"sex\":\"FEMALE\","
				+ "\"dateOfBirth\":\"2020-01-02\",\"notes\":\"healthy\"}";
	}

	private Long numberProperty(String json, String property) {
		Matcher matcher = Pattern.compile("\"" + Pattern.quote(property) + "\":([0-9]+)").matcher(json);
		assertThat(matcher.find()).as("JSON property %s exists", property).isTrue();
		return Long.parseLong(matcher.group(1));
	}

	private record TestUser(User user, String token) {
	}
}
