package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import za.co.smartcollar.api.device.DeviceCredentialService;
import za.co.smartcollar.api.device.dto.DeviceCredentialProvisionResponse;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_telemetry_ingestion_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
class TelemetryIngestionIntegrationTest {

	private static final String INGESTION_PATH = "/api/device/v1/telemetry/batches";
	private static final String DEVICE_AUTH_SCHEME = "Device ";

	@Autowired
	private MockMvc mockMvc;

	@Autowired
	private UserService userService;

	@Autowired
	private FarmService farmService;

	@Autowired
	private CollarService collarService;

	@Autowired
	private AnimalRepository animalRepository;

	@Autowired
	private CollarRepository collarRepository;

	@Autowired
	private CollarAnimalAssignmentRepository assignmentRepository;

	@Autowired
	private DeviceCredentialService credentialService;

	@Autowired
	private JwtTokenService jwtTokenService;

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Test
	void persistsFullSnapshotWithPrincipalIdentityServerOriginAndHistoricalAssignment() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", true);
		Instant measuredAt = Instant.now().minusSeconds(60).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
		CollarAnimalAssignment assignment = addAssignment(
				fixture, measuredAt.minusSeconds(3600), measuredAt.plusSeconds(3600));
		String eventUuid = UUID.randomUUID().toString();
		String reading = validReading(eventUuid, measuredAt)
				.replace("\"schemaVersion\":1", "\"schemaVersion\":1,\"collarId\":999,\"farmId\":999,"
						+ "\"assignmentId\":999,\"dataOrigin\":\"SIMULATED\"");

		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + fixture.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(batch(reading)))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.acceptedCount").value(1))
				.andExpect(jsonPath("$.results[0].status").value("ACCEPTED"))
				.andExpect(jsonPath("$.results[0].readingId").isNumber())
				.andExpect(jsonPath("$.results[0].receivedAt").isNotEmpty());

		assertThat(jdbcTemplate.queryForObject(
				"SELECT collar_id FROM collar_telemetry_readings WHERE event_uuid = ?",
				Long.class,
				eventUuid)).isEqualTo(fixture.collar().getId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT farm_id FROM collar_telemetry_readings WHERE event_uuid = ?",
				Long.class,
				eventUuid)).isEqualTo(fixture.farm().getId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT assignment_id FROM collar_telemetry_readings WHERE event_uuid = ?",
				Long.class,
				eventUuid)).isEqualTo(assignment.getAssignmentId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT data_origin FROM collar_telemetry_readings WHERE event_uuid = ?",
				String.class,
				eventUuid)).isEqualTo("PHYSICAL");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT temperature_c FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.math.BigDecimal.class,
				eventUuid)).isEqualByComparingTo("38.20");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT measured_at FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.sql.Timestamp.class,
				eventUuid).toInstant()).isEqualTo(measuredAt);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT received_at FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.sql.Timestamp.class,
				eventUuid).toInstant()).isAfter(measuredAt);
	}

	@Test
	void derivesSimulatedOriginFromRegisteredCollar() throws Exception {
		Fixture fixture = createFixture("SIMULATED", false);
		String eventUuid = UUID.randomUUID().toString();

		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + fixture.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(batch(validReading(eventUuid, Instant.now().minusSeconds(5)))))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.results[0].status").value("ACCEPTED"));

		assertThat(jdbcTemplate.queryForObject(
				"SELECT data_origin FROM collar_telemetry_readings WHERE event_uuid = ?",
				String.class,
				eventUuid)).isEqualTo("SIMULATED");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT assignment_id FROM collar_telemetry_readings WHERE event_uuid = ?",
				Long.class,
				eventUuid)).isNull();
	}

	@Test
	void duplicateEventsAreReportedWithoutOverwritingTheOriginalSnapshot() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", false);
		String eventUuid = UUID.randomUUID().toString();
		String reading = validReading(eventUuid, Instant.now().minusSeconds(5));

		postBatch(fixture, batch(reading))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.results[0].status").value("ACCEPTED"));
		postBatch(fixture, batch(reading.replace("\"temperatureC\":38.2", "\"temperatureC\":41.5")))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.duplicateCount").value(1))
				.andExpect(jsonPath("$.results[0].status").value("DUPLICATE"));

		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM collar_telemetry_readings WHERE collar_id = ? AND event_uuid = ?",
				Integer.class,
				fixture.collar().getId(),
				eventUuid)).isEqualTo(1);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT temperature_c FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.math.BigDecimal.class,
				eventUuid)).isEqualByComparingTo("38.20");
	}

	@Test
	void collarCreationReassignmentAndUnassignmentPreserveHistoryAndHistoricalTelemetry() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", true);
		CollarAnimalAssignment first = assignmentRepository
				.findFirstByCollarIdAndFarmIdAndEndedAtIsNull(fixture.collar().getId(), fixture.farm().getId())
				.orElseThrow();
		Animal secondAnimal = animalRepository.saveAndFlush(new Animal(fixture.farm(), "Second", "CATTLE"));
		Thread.sleep(5);
		Collar reassigned = collarService.updateCollar(fixture.user().getId(), fixture.farm().getId(),
				fixture.collar().getId(), secondAnimal.getId(), "PHYSICAL", fixture.collar().getDeviceIdentifier(),
				fixture.collar().getName(), true);
		CollarAnimalAssignment endedFirst = assignmentRepository.findById(first.getAssignmentId()).orElseThrow();
		CollarAnimalAssignment second = assignmentRepository
				.findFirstByCollarIdAndFarmIdAndEndedAtIsNull(fixture.collar().getId(), fixture.farm().getId())
				.orElseThrow();
		assertThat(endedFirst.getEndedAt()).isNotNull();
		assertThat(second.getAnimalId()).isEqualTo(secondAnimal.getId());
		assertThat(second.getStartedAt()).isAfterOrEqualTo(endedFirst.getEndedAt());

		String eventUuid = UUID.randomUUID().toString();
		postBatch(fixture, batch(validReading(eventUuid, first.getStartedAt().plusMillis(1))))
				.andExpect(status().isOk()).andExpect(jsonPath("$.results[0].status").value("ACCEPTED"));
		assertThat(jdbcTemplate.queryForObject("SELECT assignment_id FROM collar_telemetry_readings WHERE event_uuid = ?",
				Long.class, eventUuid)).isEqualTo(first.getAssignmentId());

		collarService.updateCollar(fixture.user().getId(), fixture.farm().getId(), fixture.collar().getId(), null,
				"PHYSICAL", reassigned.getDeviceIdentifier(), reassigned.getName(), true);
		assertThat(assignmentRepository.findFirstByCollarIdAndFarmIdAndEndedAtIsNull(
				fixture.collar().getId(), fixture.farm().getId())).isEmpty();
		assertThat(assignmentRepository.findAllByCollarIdAndFarmIdOrderByStartedAtAsc(
				fixture.collar().getId(), fixture.farm().getId())).hasSize(2);
	}

	@Test
	void acceptsPartialActivityTemperatureAndBatteryAsMissing() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", false);
		String eventUuid = UUID.randomUUID().toString();
		String partial = validReading(eventUuid, Instant.now().minusSeconds(5))
				.replace("\"activityPercent\":42.5,", "")
				.replace("\"temperatureC\":38.2,", "")
				.replace("\"batteryPercent\":82.5,", "");
		postBatch(fixture, batch(partial)).andExpect(status().isOk())
				.andExpect(jsonPath("$.results[0].status").value("ACCEPTED"));
		assertThat(jdbcTemplate.queryForObject("SELECT activity_percent FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.math.BigDecimal.class, eventUuid)).isNull();
		assertThat(jdbcTemplate.queryForObject("SELECT temperature_c FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.math.BigDecimal.class, eventUuid)).isNull();
		assertThat(jdbcTemplate.queryForObject("SELECT battery_percent FROM collar_telemetry_readings WHERE event_uuid = ?",
				java.math.BigDecimal.class, eventUuid)).isNull();
		mockMvc.perform(get("/api/farms/{farmId}/collars/{collarId}/telemetry/latest",
						fixture.farm().getId(), fixture.collar().getId())
						.header("Authorization", "Bearer " + jwtTokenService.issueAccessToken(fixture.user()).value()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.activityPercent").value(org.hamcrest.Matchers.nullValue()))
				.andExpect(jsonPath("$.temperatureC").value(org.hamcrest.Matchers.nullValue()))
				.andExpect(jsonPath("$.batteryPercent").value(org.hamcrest.Matchers.nullValue()));
	}

	@Test
	void collarAssignmentRejectsCrossFarmAnimalsAndOverlappingPeriods() {
		Fixture fixture = createFixture("PHYSICAL", true);
		String otherSuffix = UUID.randomUUID().toString();
		User otherUser = userService.createUser(otherSuffix + "@example.test", "test-password-hash", "Other Owner");
		Farm otherFarm = farmService.createFarm(otherUser.getId(), "Other Farm " + otherSuffix);
		Animal foreignAnimal = animalRepository.saveAndFlush(new Animal(otherFarm, "Foreign", "CATTLE"));
		org.assertj.core.api.Assertions.assertThatThrownBy(() -> collarService.updateCollar(
				fixture.user().getId(), fixture.farm().getId(), fixture.collar().getId(), foreignAnimal.getId(),
				"PHYSICAL", fixture.collar().getDeviceIdentifier(), fixture.collar().getName(), true))
				.isInstanceOf(RuntimeException.class);

		Instant futureStart = Instant.now().plusSeconds(30);
		assignmentRepository.saveAndFlush(new CollarAnimalAssignment(fixture.collar().getId(),
				fixture.farm().getId(), fixture.animalId(), futureStart, futureStart.plusSeconds(30)));
		Animal another = animalRepository.saveAndFlush(new Animal(fixture.farm(), "Another", "CATTLE"));
		org.assertj.core.api.Assertions.assertThatThrownBy(() -> collarService.updateCollar(
				fixture.user().getId(), fixture.farm().getId(), fixture.collar().getId(), another.getId(),
				"PHYSICAL", fixture.collar().getDeviceIdentifier(), fixture.collar().getName(), true))
				.isInstanceOf(RuntimeException.class)
				.hasMessageContaining("overlaps");
	}

	@Test
	void simulatorGatewayHealthIsAuthenticatedFarmScopedAndExplicitlySimulated() throws Exception {
		Fixture simulator = createFixture("SIMULATED", false);
		Fixture otherFarm = createFixture("SIMULATED", false);
		String deviceHealthPath = "/api/device/v1/simulator/health";
		String farmHealthPath = "/api/farms/" + simulator.farm().getId()
				+ "/collars/" + simulator.collar().getId() + "/simulator/health";

		mockMvc.perform(post(deviceHealthPath)
						.header("Authorization", DEVICE_AUTH_SCHEME + simulator.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"queuedTelemetryCount\":4,\"rejectedTelemetryCount\":1}"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.collarId").value(simulator.collar().getId()))
				.andExpect(jsonPath("$.farmId").value(simulator.farm().getId()))
				.andExpect(jsonPath("$.gatewayMode").value("UNITY_SIMULATED"))
				.andExpect(jsonPath("$.queuedTelemetryCount").value(4))
				.andExpect(jsonPath("$.rejectedTelemetryCount").value(1))
				.andExpect(jsonPath("$.lastReportedAt").isNotEmpty());

		mockMvc.perform(get(farmHealthPath)
						.header("Authorization", "Bearer "
								+ jwtTokenService.issueAccessToken(simulator.user()).value()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.gatewayMode").value("UNITY_SIMULATED"))
				.andExpect(jsonPath("$.queuedTelemetryCount").value(4));

		mockMvc.perform(get(farmHealthPath)
						.header("Authorization", "Bearer "
								+ jwtTokenService.issueAccessToken(otherFarm.user()).value()))
				.andExpect(status().isForbidden());

		mockMvc.perform(post(deviceHealthPath)
						.header("Authorization", DEVICE_AUTH_SCHEME + simulator.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"queuedTelemetryCount\":1,\"rejectedTelemetryCount\":2}"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(post(deviceHealthPath)
						.header("Authorization", DEVICE_AUTH_SCHEME + simulator.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"queuedTelemetryCount\":1}"))
				.andExpect(status().isBadRequest());

		Fixture physical = createFixture("PHYSICAL", false);
		mockMvc.perform(post(deviceHealthPath)
						.header("Authorization", DEVICE_AUTH_SCHEME + physical.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"queuedTelemetryCount\":0,\"rejectedTelemetryCount\":0}"))
				.andExpect(status().isConflict());
	}

	@Test
	void mixedBatchAcceptsValidReadingsAndReportsEachInvalidItem() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", false);
		String valid = validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(5));
		String invalidRange = validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(5))
				.replace("\"activityPercent\":42.5", "\"activityPercent\":101");
		String missingStatus = validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(5))
				.replace("\"gpsFixStatus\":\"FIX_3D\",", "");
		String invalidUuid = validReading("not-a-uuid", Instant.now().minusSeconds(5));

		postBatch(fixture, batch(valid, invalidRange, missingStatus, invalidUuid))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.acceptedCount").value(1))
				.andExpect(jsonPath("$.rejectedCount").value(3))
				.andExpect(jsonPath("$.results[0].status").value("ACCEPTED"))
				.andExpect(jsonPath("$.results[1].status").value("REJECTED"))
				.andExpect(jsonPath("$.results[1].reason").value("activityPercent must be between 0 and 100"))
				.andExpect(jsonPath("$.results[2].status").value("REJECTED"))
				.andExpect(jsonPath("$.results[2].reason").value("gpsFixStatus is missing or unsupported"))
				.andExpect(jsonPath("$.results[3].status").value("REJECTED"));

		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM collar_telemetry_readings WHERE collar_id = ?",
				Integer.class,
				fixture.collar().getId())).isEqualTo(1);
	}

	@Test
	void rejectsEmptyOversizedAndInvalidMeasurementBatches() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", false);
		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + fixture.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"readings\":[]}"))
				.andExpect(status().isBadRequest());

		StringBuilder oversized = new StringBuilder("{\"readings\":[");
		for (int index = 0; index < 101; index++) {
			if (index > 0) {
				oversized.append(',');
			}
			oversized.append(validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(5)));
		}
		oversized.append("]}");
		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + fixture.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(oversized.toString()))
				.andExpect(status().isBadRequest());

		String valid = validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(5));
		String invalidLatitude = valid.replace("\"gpsLatitude\":-25.123456", "\"gpsLatitude\":91");
		String invalidPrecision = valid.replace("\"activityPercent\":42.5", "\"activityPercent\":42.555");
		String old = validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(31L * 24 * 3600));
		String future = validReading(UUID.randomUUID().toString(), Instant.now().plusSeconds(10 * 60));

		postBatch(fixture, batch(invalidLatitude, invalidPrecision, old, future))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.acceptedCount").value(0))
				.andExpect(jsonPath("$.rejectedCount").value(4))
				.andExpect(jsonPath("$.results[0].reason")
						.value("GPS coordinates are outside valid latitude or longitude ranges"))
				.andExpect(jsonPath("$.results[1].reason")
						.value("Numeric values exceed the supported database precision"))
				.andExpect(jsonPath("$.results[2].reason")
						.value("measuredAt is older than the permitted offline backfill window"))
				.andExpect(jsonPath("$.results[3].reason")
						.value("measuredAt exceeds the permitted future clock skew"));
	}

	@Test
	void requiresHistoryForCurrentlyAssignedCollarsAndRejectsAmbiguousHistory() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", true);
		String missingEvent = UUID.randomUUID().toString();
		postBatch(fixture, batch(validReading(missingEvent, Instant.now().minusSeconds(5))))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.results[0].status").value("REJECTED"))
				.andExpect(jsonPath("$.results[0].reason")
						.value("No historical animal assignment matches this measurement"));

		Instant measuredAt = Instant.now().minusSeconds(60);
		CollarAnimalAssignment assignment = addAssignment(
				fixture, measuredAt.minusSeconds(300), measuredAt.plusSeconds(300));
		String validEvent = UUID.randomUUID().toString();
		postBatch(fixture, batch(validReading(validEvent, measuredAt)))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.results[0].status").value("ACCEPTED"));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT assignment_id FROM collar_telemetry_readings WHERE event_uuid = ?",
				Long.class,
				validEvent)).isEqualTo(assignment.getAssignmentId());

		addAssignment(fixture, measuredAt.minusSeconds(200), measuredAt.plusSeconds(200));
		postBatch(fixture, batch(validReading(UUID.randomUUID().toString(), measuredAt)))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.results[0].status").value("REJECTED"))
				.andExpect(jsonPath("$.results[0].reason")
						.value("Multiple historical animal assignments match this measurement"));
	}

	@Test
	void deviceAuthenticationAndFarmerJwtRemainSeparatedForIngestion() throws Exception {
		Fixture fixture = createFixture("PHYSICAL", false);
		String validBatch = batch(validReading(UUID.randomUUID().toString(), Instant.now().minusSeconds(5)));

		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + "invalid")
						.contentType(MediaType.APPLICATION_JSON)
						.content(validBatch))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", "Bearer " + jwtTokenService.issueAccessToken(fixture.user()).value())
						.contentType(MediaType.APPLICATION_JSON)
						.content(validBatch))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get("/api/farms/{farmId}", fixture.farm().getId())
						.header("Authorization", "Device " + fixture.credential()))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get("/api/farms/{farmId}", fixture.farm().getId())
						.header("Authorization", "Bearer " + jwtTokenService.issueAccessToken(fixture.user()).value()))
				.andExpect(status().isOk());

		DeviceCredentialProvisionResponse expiring = credentialService.provision(
				fixture.user().getId(),
				fixture.farm().getId(),
				fixture.collar().getId(),
				Instant.now().plusSeconds(2),
				null);
		Thread.sleep(2200);
		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + expiring.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(validBatch))
				.andExpect(status().isUnauthorized());

		credentialService.revoke(
				fixture.user().getId(),
				fixture.farm().getId(),
				fixture.collar().getId(),
				fixture.credentialId());
		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + fixture.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(validBatch))
				.andExpect(status().isUnauthorized());

		Collar inactive = collarRepository.findById(fixture.collar().getId()).orElseThrow();
		inactive.setActive(false);
		collarRepository.saveAndFlush(inactive);
		mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + expiring.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(validBatch))
				.andExpect(status().isUnauthorized());
	}

	private ResultActions postBatch(Fixture fixture, String body) throws Exception {
		return mockMvc.perform(post(INGESTION_PATH)
						.header("Authorization", DEVICE_AUTH_SCHEME + fixture.credential())
						.contentType(MediaType.APPLICATION_JSON)
						.content(body));
	}

	private Fixture createFixture(String collarType, boolean currentlyAssigned) {
		String suffix = UUID.randomUUID().toString();
		User user = userService.createUser(
				suffix + "@example.test", "test-password-hash", "Telemetry Test Owner");
		Farm farm = farmService.createFarm(user.getId(), "Telemetry Farm " + suffix);
		Animal animal = animalRepository.saveAndFlush(new Animal(farm, "Animal " + suffix, "CATTLE"));
		Long currentAnimalId = currentlyAssigned ? animal.getId() : null;
		Collar collar = collarService.createCollar(
				user.getId(),
				farm.getId(),
				currentAnimalId,
				collarType,
				"telemetry-" + suffix,
				"Telemetry test collar");
		DeviceCredentialProvisionResponse credential = credentialService.provision(
				user.getId(), farm.getId(), collar.getId(), null, null);
		return new Fixture(user, farm, collar, animal.getId(), credential.credentialId(), credential.credential());
	}

	private CollarAnimalAssignment addAssignment(Fixture fixture, Instant startedAt, Instant endedAt) {
		assignmentRepository.findFirstByCollarIdAndFarmIdAndEndedAtIsNull(
				fixture.collar().getId(), fixture.farm().getId()).ifPresent(current -> {
				if (current.getStartedAt().isAfter(startedAt)) assignmentRepository.delete(current);
			});
		return assignmentRepository.saveAndFlush(new CollarAnimalAssignment(
				fixture.collar().getId(),
				fixture.farm().getId(),
				fixture.animalId(),
				startedAt,
				endedAt));
	}

	private String validReading(String eventUuid, Instant measuredAt) {
		return """
				{"eventUuid":"%s","measuredAt":"%s","gpsLatitude":-25.123456,"gpsLongitude":28.123456,
				"gpsFixStatus":"FIX_3D","activityPercent":42.5,"movementState":"WALKING",
				"temperatureC":38.2,"batteryPercent":82.5,"batteryCondition":"NORMAL",
				"loraCommunicationStatus":"CONNECTED","loraRssiDbm":-85,"esp32Status":"OK","schemaVersion":1}
				""".formatted(eventUuid, measuredAt);
	}

	private String batch(String... readings) {
		return "{\"readings\":[" + String.join(",", readings) + "]}";
	}

	private record Fixture(
			User user,
			Farm farm,
			Collar collar,
			Long animalId,
			String credentialId,
			String credential) {
	}
}
