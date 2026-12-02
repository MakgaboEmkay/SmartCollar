package za.co.smartcollar.api;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.web.servlet.MockMvc;
import za.co.smartcollar.api.device.DeviceCredentialService;
import za.co.smartcollar.api.device.dto.DeviceCredentialProvisionResponse;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmMemberService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_telemetry_retrieval_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
class TelemetryRetrievalIntegrationTest {

	private static final String DEVICE_AUTH_SCHEME = "Device ";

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
	private AnimalRepository animalRepository;

	@Autowired
	private CollarAnimalAssignmentRepository assignmentRepository;

	@Autowired
	private TelemetryReadingRepository readingRepository;

	@Autowired
	private DeviceCredentialService credentialService;

	@Autowired
	private JwtTokenService jwtTokenService;

	@Test
	void latestReturnsPersistedReadingAndItsHistoricalAssignment() throws Exception {
		User owner = createUser("Owner");
		Farm farm = farmService.createFarm(owner.getId(), "Telemetry assignment farm " + UUID.randomUUID());
		Animal historicalAnimal = animalRepository.saveAndFlush(new Animal(
				farm, "Historical animal " + UUID.randomUUID(), "CATTLE"));
		Animal currentAnimal = animalRepository.saveAndFlush(new Animal(
				farm, "Current animal " + UUID.randomUUID(), "CATTLE"));
		Collar collar = collarService.createCollar(
				owner.getId(),
				farm.getId(),
				currentAnimal.getId(),
				"PHYSICAL",
				"telemetry-assignment-" + UUID.randomUUID(),
				"Telemetry assignment collar");
		FarmFixture fixture = new FarmFixture(owner, farm, collar, bearer(owner));
		Instant measuredEarlier = Instant.parse("2026-11-30T10:00:00Z");
		Instant measuredLatest = Instant.parse("2026-11-30T10:10:00Z");
		CollarAnimalAssignment historicalAssignment = assignmentRepository.saveAndFlush(
				new CollarAnimalAssignment(
						collar.getId(),
						fixture.farm().getId(),
						historicalAnimal.getId(),
						measuredEarlier.minusSeconds(3600),
						measuredLatest.plusSeconds(3600)));
		saveReading(
				fixture, measuredEarlier, measuredLatest.plusSeconds(60),
				historicalAssignment.getAssignmentId(), "PHYSICAL");
		TelemetryReading latest = saveReading(
				fixture, measuredLatest, measuredLatest.plusSeconds(5),
				historicalAssignment.getAssignmentId(), "PHYSICAL");

		mockMvc.perform(get(telemetryPath(fixture) + "/latest")
						.header("Authorization", fixture.ownerToken()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.eventUuid").value(latest.getEventUuid()))
				.andExpect(jsonPath("$.measuredAt").value(measuredLatest.toString()))
				.andExpect(jsonPath("$.receivedAt").value(measuredLatest.plusSeconds(5).toString()))
				.andExpect(jsonPath("$.animalAssignment.assignmentId")
						.value(historicalAssignment.getAssignmentId()))
				.andExpect(jsonPath("$.animalAssignment.animalId").value(historicalAnimal.getId()))
				.andExpect(jsonPath("$.animalAssignment.animalId").value(org.hamcrest.Matchers.not(currentAnimal.getId())))
				.andExpect(jsonPath("$.gpsLatitude").value(-25.123456))
				.andExpect(jsonPath("$.gpsLongitude").value(28.123456))
				.andExpect(jsonPath("$.activityPercent").value(42.5))
				.andExpect(jsonPath("$.movementState").value("WALKING"))
				.andExpect(jsonPath("$.temperatureC").value(38.2))
				.andExpect(jsonPath("$.batteryPercent").value(82.5))
				.andExpect(jsonPath("$.loraCommunicationStatus").value("CONNECTED"))
				.andExpect(jsonPath("$.loraRssiDbm").value(-85))
				.andExpect(jsonPath("$.esp32Status").value("OK"))
				.andExpect(jsonPath("$.dataOrigin").value("PHYSICAL"))
				.andExpect(jsonPath("$.schemaVersion").value(1));
	}

	@Test
	void historyIsNewestFirstPaginatedAndFilteredByMeasurementTime() throws Exception {
		FarmFixture fixture = createFarmFixture("SIMULATED", null);
		Instant start = Instant.parse("2026-11-30T10:00:00Z");
		List<TelemetryReading> readings = new ArrayList<>();
		for (int index = 0; index < 5; index++) {
			Instant measuredAt = start.plusSeconds(index * 60L);
			readings.add(saveReading(
					fixture, measuredAt, measuredAt.plusSeconds(10), null, "SIMULATED"));
		}

		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("page", "0")
						.param("size", "2"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.page").value(0))
				.andExpect(jsonPath("$.size").value(2))
				.andExpect(jsonPath("$.totalElements").value(5))
				.andExpect(jsonPath("$.totalPages").value(3))
				.andExpect(jsonPath("$.content[0].eventUuid").value(readings.get(4).getEventUuid()))
				.andExpect(jsonPath("$.content[1].eventUuid").value(readings.get(3).getEventUuid()));

		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("page", "2")
						.param("size", "2"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content.length()").value(1))
				.andExpect(jsonPath("$.content[0].eventUuid").value(readings.get(0).getEventUuid()));

		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("from", start.plusSeconds(60).toString())
						.param("to", start.plusSeconds(180).toString())
						.param("page", "0")
						.param("size", "20"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(3))
				.andExpect(jsonPath("$.content[0].eventUuid").value(readings.get(3).getEventUuid()))
				.andExpect(jsonPath("$.content[2].eventUuid").value(readings.get(1).getEventUuid()))
				.andExpect(jsonPath("$.content[0].dataOrigin").value("SIMULATED"));
	}

	@Test
	void measurementTimeTiesAreOrderedByDescendingReadingId() throws Exception {
		FarmFixture fixture = createFarmFixture("PHYSICAL", null);
		Instant measuredAt = Instant.parse("2026-11-30T10:00:00Z");
		TelemetryReading first = saveReading(
				fixture, measuredAt, measuredAt.plusSeconds(5), null, "PHYSICAL");
		TelemetryReading second = saveReading(
				fixture, measuredAt, measuredAt.plusSeconds(4), null, "PHYSICAL");

		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("size", "2"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content[0].eventUuid").value(second.getEventUuid()))
				.andExpect(jsonPath("$.content[1].eventUuid").value(first.getEventUuid()));
	}

	@Test
	void historyValidatesDateRangeAndReturnsConsistentEmptyResults() throws Exception {
		FarmFixture fixture = createFarmFixture("PHYSICAL", null);
		String path = telemetryPath(fixture);

		mockMvc.perform(get(path)
						.header("Authorization", fixture.ownerToken())
						.param("from", "2026-11-30T12:00:00Z")
						.param("to", "2026-11-30T11:00:00Z"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(path)
						.header("Authorization", fixture.ownerToken())
						.param("from", "not-a-timestamp"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(path).header("Authorization", fixture.ownerToken()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content.length()").value(0))
				.andExpect(jsonPath("$.totalElements").value(0))
				.andExpect(jsonPath("$.totalPages").value(0))
				.andExpect(jsonPath("$.page").value(0))
				.andExpect(jsonPath("$.size").value(20));
		mockMvc.perform(get(path + "/latest").header("Authorization", fixture.ownerToken()))
				.andExpect(status().isNotFound())
				.andExpect(jsonPath("$.detail").value("Resource not found"));
	}

	@Test
	void allFarmRolesMayReadButNonMembersCannot() throws Exception {
		FarmFixture fixture = createFarmFixture("PHYSICAL", null);
		saveReading(fixture, Instant.now().minusSeconds(10), Instant.now().minusSeconds(5), null, "PHYSICAL");
		for (String role : List.of("ADMIN", "STAFF", "VIEWER")) {
			User member = createUser(role + " reader");
			farmMemberService.addMember(fixture.owner().getId(), fixture.farm().getId(), member.getId(), role);
			mockMvc.perform(get(telemetryPath(fixture) + "/latest")
							.header("Authorization", bearer(member)))
					.andExpect(status().isOk());
		}

		FarmFixture otherFarm = createFarmFixture("PHYSICAL", null);
		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", otherFarm.ownerToken()))
				.andExpect(status().isForbidden());
	}

	@Test
	void farmAndCollarScopeAndMissingCollarsDoNotLeakTelemetry() throws Exception {
		FarmFixture first = createFarmFixture("PHYSICAL", null);
		FarmFixture second = createFarmFixture("SIMULATED", null);
		saveReading(first, Instant.now().minusSeconds(10), Instant.now().minusSeconds(5), null, "PHYSICAL");
		saveReading(second, Instant.now().minusSeconds(10), Instant.now().minusSeconds(5), null, "SIMULATED");

		mockMvc.perform(get(telemetryPath(first) + "/latest")
						.header("Authorization", first.ownerToken()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.dataOrigin").value("PHYSICAL"));
		mockMvc.perform(get(telemetryPath(second) + "/latest")
						.header("Authorization", first.ownerToken()))
				.andExpect(status().isForbidden());
		mockMvc.perform(get("/api/farms/{farmId}/collars/{collarId}/telemetry/latest",
						first.farm().getId(), second.collar().getId())
						.header("Authorization", first.ownerToken()))
				.andExpect(status().isNotFound());
		mockMvc.perform(get("/api/farms/{farmId}/collars/{collarId}/telemetry/latest",
						first.farm().getId(), 999999)
						.header("Authorization", first.ownerToken()))
				.andExpect(status().isNotFound());
		mockMvc.perform(get("/api/farms/{farmId}/collars/{collarId}/telemetry",
						first.farm().getId(), 999999)
						.header("Authorization", first.ownerToken()))
				.andExpect(status().isNotFound());
	}

	@Test
	void jwtIsRequiredAndDeviceCredentialsCannotReadFarmerTelemetry() throws Exception {
		FarmFixture fixture = createFarmFixture("PHYSICAL", null);
		saveReading(fixture, Instant.now().minusSeconds(10), Instant.now().minusSeconds(5), null, "PHYSICAL");
		DeviceCredentialProvisionResponse deviceCredential = credentialService.provision(
				fixture.owner().getId(),
				fixture.farm().getId(),
				fixture.collar().getId(),
				null,
				null);

		mockMvc.perform(get(telemetryPath(fixture) + "/latest"))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get(telemetryPath(fixture) + "/latest")
						.header("Authorization", DEVICE_AUTH_SCHEME + deviceCredential.credential()))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get(telemetryPath(fixture) + "/latest")
						.header("Authorization", fixture.ownerToken()))
				.andExpect(status().isOk());
	}

	@Test
	void paginationDefaultsAndMaximumBoundariesAreEnforced() throws Exception {
		FarmFixture fixture = createFarmFixture("SIMULATED", null);
		Instant start = Instant.parse("2026-11-30T12:00:00Z");
		for (int index = 0; index < 21; index++) {
			Instant measuredAt = start.plusSeconds(index);
			saveReading(fixture, measuredAt, measuredAt.plusSeconds(1), null, "SIMULATED");
		}

		mockMvc.perform(get(telemetryPath(fixture)).header("Authorization", fixture.ownerToken()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.page").value(0))
				.andExpect(jsonPath("$.size").value(20))
				.andExpect(jsonPath("$.totalElements").value(21))
				.andExpect(jsonPath("$.totalPages").value(2))
				.andExpect(jsonPath("$.content.length()").value(20));
		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("page", "1"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content.length()").value(1));
		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("size", "100"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.size").value(100))
				.andExpect(jsonPath("$.content.length()").value(21));
		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("page", "-1"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("size", "0"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(telemetryPath(fixture))
						.header("Authorization", fixture.ownerToken())
						.param("size", "101"))
				.andExpect(status().isBadRequest());
	}

	private FarmFixture createFarmFixture(String collarType, Long currentAnimalId) {
		String suffix = UUID.randomUUID().toString();
		User owner = createUser("Owner");
		Farm farm = farmService.createFarm(owner.getId(), "Telemetry read farm " + suffix);
		Collar collar = collarService.createCollar(
				owner.getId(),
				farm.getId(),
				currentAnimalId,
				collarType,
				"telemetry-read-" + suffix,
				"Telemetry read collar");
		return new FarmFixture(owner, farm, collar, bearer(owner));
	}

	private Animal createAnimal(FarmFixture fixture, String name) {
		return animalRepository.saveAndFlush(new Animal(
				fixture.farm(), name + " " + UUID.randomUUID(), "CATTLE"));
	}

	private TelemetryReading saveReading(
			FarmFixture fixture,
			Instant measuredAt,
			Instant receivedAt,
			Long assignmentId,
			String origin) {
		return readingRepository.saveAndFlush(new TelemetryReading(
				UUID.randomUUID().toString(),
				fixture.collar().getId(),
				fixture.farm().getId(),
				assignmentId,
				origin,
				measuredAt,
				receivedAt,
				new BigDecimal("-25.123456"),
				new BigDecimal("28.123456"),
				"FIX_3D",
				new BigDecimal("42.50"),
				"WALKING",
				new BigDecimal("38.20"),
				new BigDecimal("82.50"),
				"NORMAL",
				"CONNECTED",
				(short) -85,
				"OK",
				(short) 1));
	}

	private User createUser(String description) {
		String suffix = UUID.randomUUID().toString();
		return userService.createUser(
				suffix + "@example.test", "test-password-hash", description + " " + suffix);
	}

	private String bearer(User user) {
		return "Bearer " + jwtTokenService.issueAccessToken(user).value();
	}

	private String telemetryPath(FarmFixture fixture) {
		return "/api/farms/" + fixture.farm().getId()
				+ "/collars/" + fixture.collar().getId() + "/telemetry";
	}

	private record FarmFixture(User owner, Farm farm, Collar collar, String ownerToken) {
	}
}
