package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.herdguardian.HerdGuardianProcessingService;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.smartresponse.SmartResponseDelivery;
import za.co.smartcollar.api.smartresponse.SmartResponseDeliveryProvider;
import za.co.smartcollar.api.smartresponse.SmartResponseDeliveryResult;
import za.co.smartcollar.api.smartresponse.SmartResponseDispatchService;
import za.co.smartcollar.api.smartresponse.SmartResponseProviderException;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmMemberService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;

@SpringBootTest(properties = {
		"spring.datasource.url=jdbc:h2:mem:smartcollar_herd_guardian_test;MODE=MySQL;DB_CLOSE_DELAY=-1",
		"smartcollar.herd-guardian.minimum-samples=10",
		"smartcollar.herd-guardian.maximum-samples=10"
})
@AutoConfigureMockMvc
@Import(HerdGuardianIntegrationTest.SmartResponseProviderTestConfiguration.class)
class HerdGuardianIntegrationTest {

	private static final String INTELLIGENCE_PATH = "/api/farms/%d/herd-guardian";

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
	private CollarRepository collarRepository;

	@Autowired
	private CollarAnimalAssignmentRepository assignmentRepository;

	@Autowired
	private TelemetryReadingRepository readingRepository;

	@Autowired
	private HerdGuardianProcessingService processingService;

	@Autowired
	private JwtTokenService jwtTokenService;

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Autowired
	private SmartResponseDispatchService smartResponseDispatchService;

	@Test
	void baselineUsesPhysicalReadingsFromHistoricalAssignmentAndReportsInsufficientData() throws Exception {
		Fixture fixture = createFixture();
		Animal historicalAnimal = fixture.animal();
		Animal currentAnimal = animalRepository.saveAndFlush(new Animal(
				fixture.farm(), "Current animal " + UUID.randomUUID(), "CATTLE"));
		Collar collar = collarService.createCollar(
				fixture.owner().getId(),
				fixture.farm().getId(),
				currentAnimal.getId(),
				"PHYSICAL",
				"herd-guardian-reassigned-" + UUID.randomUUID(),
				"Reassigned collar");

		Instant firstSample = Instant.now().minusSeconds(3600).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
		CollarAnimalAssignment oldAssignment = assignmentRepository.saveAndFlush(
				new CollarAnimalAssignment(
						collar.getId(),
						fixture.farm().getId(),
						historicalAnimal.getId(),
						firstSample.minusSeconds(600),
						firstSample.plusSeconds(600)));
		CollarAnimalAssignment newAssignment = assignmentRepository.saveAndFlush(
				new CollarAnimalAssignment(
						collar.getId(),
						fixture.farm().getId(),
						currentAnimal.getId(),
						firstSample.plusSeconds(600),
						null));

		for (int index = 0; index < 12; index++) {
			BigDecimal temperature = index < 2
					? new BigDecimal("30.00")
					: new BigDecimal("38.20");
			saveReading(collar, fixture.farm(), oldAssignment, firstSample.plusSeconds(index * 30L),
					"PHYSICAL", temperature, new BigDecimal("50.00"));
		}
		TelemetryReading simulated = saveReading(
				collar, fixture.farm(), oldAssignment, firstSample.plusSeconds(400),
				"SIMULATED", new BigDecimal("41.00"), new BigDecimal("90.00"));
		saveReading(collar, fixture.farm(), newAssignment, firstSample.plusSeconds(1200),
				"PHYSICAL", new BigDecimal("39.00"), new BigDecimal("70.00"));

		String baselinePath = "/api/farms/%d/animals/%d/herd-guardian/baseline"
				.formatted(fixture.farm().getId(), historicalAnimal.getId());
		mockMvc.perform(get(baselinePath).header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.animalId").value(historicalAnimal.getId()))
				.andExpect(jsonPath("$.status").value("READY"))
				.andExpect(jsonPath("$.algorithmVersion").value("robust-median-mad-v1"))
				.andExpect(jsonPath("$.latestMeasurementAt")
						.value(firstSample.plusSeconds(330).toString()));

		assertThat(jdbcTemplate.queryForObject(
				"SELECT sample_count FROM herd_guardian_baseline_metrics "
						+ "WHERE metric_name = 'TEMPERATURE_C' AND hour_of_day_utc = 24 "
						+ "AND baseline_id = (SELECT baseline_id FROM herd_guardian_baselines WHERE animal_id = ?)",
				Integer.class,
				historicalAnimal.getId())).isEqualTo(10);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT median_value FROM herd_guardian_baseline_metrics "
						+ "WHERE metric_name = 'TEMPERATURE_C' AND hour_of_day_utc = 24 "
						+ "AND baseline_id = (SELECT baseline_id FROM herd_guardian_baselines WHERE animal_id = ?)",
				BigDecimal.class,
				historicalAnimal.getId())).isEqualByComparingTo("38.2");

		String currentBaselinePath = "/api/farms/%d/animals/%d/herd-guardian/baseline"
				.formatted(fixture.farm().getId(), currentAnimal.getId());
		mockMvc.perform(get(currentBaselinePath).header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("INSUFFICIENT_DATA"));

		processingService.processReading(simulated.getReadingId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_detections WHERE reading_id = ?",
				Integer.class,
				simulated.getReadingId())).isZero();
	}

	@Test
	void physicalDeviationIsExplainableIdempotentAndSupportsFarmerResponseLifecycle() throws Exception {
		Fixture fixture = createFixture();
		fixture = new Fixture(
				userService.updateProfile(fixture.owner().getId(), fixture.owner().getFullName(), "+15550000001"),
				fixture.farm(),
				fixture.animal(),
				fixture.collar(),
				fixture.token());
		User viewer = createUser("viewer");
		farmMemberService.addMember(fixture.owner().getId(), fixture.farm().getId(), viewer.getId(), "VIEWER");
		Instant firstSample = Instant.now().minusSeconds(1800).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
		CollarAnimalAssignment assignment = addAssignment(fixture, firstSample.minusSeconds(600), null);
		for (int index = 0; index < 10; index++) {
			saveReading(fixture.collar(), fixture.farm(), assignment, firstSample.plusSeconds(index * 30L),
					"PHYSICAL", new BigDecimal("38.20"), new BigDecimal("50.00"));
		}
		TelemetryReading anomalous = saveReading(
				fixture.collar(), fixture.farm(), assignment, Instant.now().minusSeconds(30),
				"PHYSICAL", new BigDecimal("42.00"), new BigDecimal("50.00"));
		TelemetryReading anomalousSecond = saveReading(
				fixture.collar(), fixture.farm(), assignment, Instant.now().minusSeconds(20),
				"PHYSICAL", new BigDecimal("42.10"), new BigDecimal("50.00"));
		TelemetryReading anomalousThird = saveReading(
				fixture.collar(), fixture.farm(), assignment, Instant.now().minusSeconds(10),
				"PHYSICAL", new BigDecimal("42.20"), new BigDecimal("50.00"));

		processingService.processReading(anomalous.getReadingId());
		processingService.processReading(anomalous.getReadingId());
		processConcurrently(anomalousSecond.getReadingId(), anomalousThird.getReadingId());

		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/detections")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(3))
				.andExpect(jsonPath("$.content[0].animalId").value(fixture.animal().getId()))
				.andExpect(jsonPath("$.content[0].collarId").value(fixture.collar().getId()))
				.andExpect(jsonPath("$.content[0].category").value("TEMPERATURE_DEVIATION"))
				.andExpect(jsonPath("$.content[0].unit").value("°C"))
				.andExpect(jsonPath("$.content[0].severity").value("HIGH"))
				.andExpect(jsonPath("$.content[0].confidence").value("LOW"))
				.andExpect(jsonPath("$.content[0].supportingSampleCount").value(10))
				.andExpect(jsonPath("$.content[0].historical").value(false))
				.andExpect(jsonPath("$.content[0].explanation").value(
						org.hamcrest.Matchers.containsString("not a veterinary diagnosis")));

		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_detections WHERE farm_id = ? AND category = 'TEMPERATURE_DEVIATION'",
				Integer.class,
				fixture.farm().getId())).isEqualTo(3);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_alerts WHERE farm_id = ? "
						+ "AND state IN ('ACTIVE', 'ACKNOWLEDGED')",
				Integer.class,
				fixture.farm().getId())).isEqualTo(1);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(DISTINCT alert_id) FROM herd_guardian_detections "
						+ "WHERE farm_id = ? AND category = 'TEMPERATURE_DEVIATION'",
				Integer.class,
				fixture.farm().getId())).isEqualTo(1);

		long alertId = jdbcTemplate.queryForObject(
				"SELECT alert_id FROM herd_guardian_alerts WHERE farm_id = ? "
						+ "AND state IN ('ACTIVE', 'ACKNOWLEDGED')",
				Long.class,
				fixture.farm().getId());
		String smartResponsePath = "/api/farms/%d/smart-response".formatted(fixture.farm().getId());
		mockMvc.perform(get(smartResponsePath + "/notifications")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(3))
				.andExpect(jsonPath("$.content[*].channel",
						org.hamcrest.Matchers.containsInAnyOrder("IN_APP", "SMS", "VOICE_CALL")));
		mockMvc.perform(get(smartResponsePath + "/alerts/" + alertId + "/notifications")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(4));
		long smsNotificationId = jdbcTemplate.queryForObject(
				"SELECT notification_id FROM smart_response_notifications "
						+ "WHERE farm_id = ? AND alert_id = ? AND recipient_user_id = ? AND channel = 'SMS'",
				Long.class,
				fixture.farm().getId(),
				alertId,
				fixture.owner().getId());
		jdbcTemplate.update(
				"UPDATE smart_response_notifications SET next_attempt_at = ? WHERE notification_id = ?",
				java.sql.Timestamp.from(Instant.now().minusSeconds(1)),
				smsNotificationId);
		smartResponseDispatchService.dispatchDueNotifications();
		assertThat(jdbcTemplate.queryForObject(
				"SELECT status FROM smart_response_notifications WHERE notification_id = ?",
				String.class,
				smsNotificationId)).isEqualTo("QUEUED");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT attempt_count FROM smart_response_notifications WHERE notification_id = ?",
				Integer.class,
				smsNotificationId)).isEqualTo(1);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT outcome FROM smart_response_notification_attempts WHERE notification_id = ?",
				String.class,
				smsNotificationId)).isEqualTo("RETRYABLE_FAILURE");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT confirmed_delivered_at FROM smart_response_notifications WHERE notification_id = ?",
				java.sql.Timestamp.class,
				smsNotificationId)).isNull();
		String smsIdempotencyKey = jdbcTemplate.queryForObject(
				"SELECT idempotency_key FROM smart_response_notifications WHERE notification_id = ?",
				String.class,
				smsNotificationId);
		jdbcTemplate.update(
				"UPDATE smart_response_notifications SET next_attempt_at = ? WHERE notification_id = ?",
				java.sql.Timestamp.from(Instant.now().minusSeconds(1)),
				smsNotificationId);
		smartResponseDispatchService.dispatchDueNotifications();
		assertThat(jdbcTemplate.queryForObject(
				"SELECT attempt_count FROM smart_response_notifications WHERE notification_id = ?",
				Integer.class,
				smsNotificationId)).isEqualTo(2);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM smart_response_notification_attempts WHERE notification_id = ?",
				Integer.class,
				smsNotificationId)).isEqualTo(2);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT idempotency_key FROM smart_response_notifications WHERE notification_id = ?",
				String.class,
				smsNotificationId)).isEqualTo(smsIdempotencyKey);
		long voiceNotificationId = jdbcTemplate.queryForObject(
				"SELECT notification_id FROM smart_response_notifications "
						+ "WHERE farm_id = ? AND alert_id = ? AND recipient_user_id = ? AND channel = 'VOICE_CALL'",
				Long.class,
				fixture.farm().getId(),
				alertId,
				fixture.owner().getId());
		jdbcTemplate.update(
				"UPDATE smart_response_notifications SET next_attempt_at = ? WHERE notification_id = ?",
				java.sql.Timestamp.from(Instant.now().minusSeconds(1)),
				voiceNotificationId);
		smartResponseDispatchService.dispatchDueNotifications();
		assertThat(jdbcTemplate.queryForObject(
				"SELECT status FROM smart_response_notifications WHERE notification_id = ?",
				String.class,
				voiceNotificationId)).isEqualTo("QUEUED");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT attempt_count FROM smart_response_notifications WHERE notification_id = ?",
				Integer.class,
				voiceNotificationId)).isZero();
		assertThat(jdbcTemplate.queryForObject(
				"SELECT next_attempt_at FROM smart_response_notifications WHERE notification_id = ?",
				java.sql.Timestamp.class,
				voiceNotificationId).toInstant()).isAfter(Instant.now());
		long inAppNotificationId = jdbcTemplate.queryForObject(
				"SELECT notification_id FROM smart_response_notifications "
						+ "WHERE farm_id = ? AND alert_id = ? AND recipient_user_id = ? AND channel = 'IN_APP'",
				Long.class,
				fixture.farm().getId(),
				alertId,
				fixture.owner().getId());
		mockMvc.perform(post(smartResponsePath + "/notifications/" + inAppNotificationId + "/read")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.channel").value("IN_APP"))
				.andExpect(jsonPath("$.readAt").isNotEmpty());
		mockMvc.perform(get(smartResponsePath + "/notifications")
						.header("Authorization", bearer(viewer)))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].channel").value("IN_APP"));
		mockMvc.perform(get(smartResponsePath + "/alerts/" + alertId + "/notifications")
						.header("Authorization", bearer(viewer)))
				.andExpect(status().isForbidden());
		mockMvc.perform(get(alertPath(fixture.farm().getId(), alertId, "evidence"))
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(3));
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/alerts/" + alertId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.supportingDetectionCount").value(3));
		mockMvc.perform(post(alertPath(fixture.farm().getId(), alertId, "acknowledge"))
						.header("Authorization", bearer(viewer))
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"note\":\"Reviewed\"}"))
				.andExpect(status().isForbidden());

		mockMvc.perform(post(alertPath(fixture.farm().getId(), alertId, "acknowledge"))
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"note\":\"Checked by farmer\"}"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.state").value("ACKNOWLEDGED"))
				.andExpect(jsonPath("$.responses[0].action").value("ACKNOWLEDGE"))
				.andExpect(jsonPath("$.responses[0].note").value("Checked by farmer"));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM smart_response_notifications "
						+ "WHERE alert_id = ? AND channel <> 'IN_APP' AND status = 'CANCELLED'",
				Integer.class,
				alertId)).isEqualTo(2);

		mockMvc.perform(post(alertPath(fixture.farm().getId(), alertId, "resolve"))
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"note\":\"Follow-up completed\"}"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.state").value("RESOLVED"))
				.andExpect(jsonPath("$.responses.length()").value(2));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM smart_response_notifications WHERE alert_id = ?",
				Integer.class,
				alertId)).isEqualTo(4);

		mockMvc.perform(post(alertPath(fixture.farm().getId(), alertId, "resolve"))
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{}"))
				.andExpect(status().isConflict());
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/alerts")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(0));
		TelemetryReading laterAnomaly = saveReading(
				fixture.collar(),
				fixture.farm(),
				assignment,
				Instant.now().minusSeconds(1),
				"PHYSICAL",
				new BigDecimal("42.50"),
				new BigDecimal("50.00"));
		processingService.processReading(laterAnomaly.getReadingId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_alerts WHERE farm_id = ?",
				Integer.class,
				fixture.farm().getId())).isEqualTo(2);
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/alerts")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1));
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/incidents")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(2));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM smart_response_notifications "
						+ "WHERE farm_id = ? AND alert_id = ? AND recipient_user_id = ?",
				Integer.class,
				fixture.farm().getId(),
				alertId,
				fixture.owner().getId())).isEqualTo(3);
	}

	@Test
	void delayedEvidenceDoesNotCreateCurrentAlertAndFarmDataIsIsolated() throws Exception {
		Fixture fixture = createFixture();
		Instant firstSample = Instant.now().minusSeconds(3600).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
		CollarAnimalAssignment assignment = addAssignment(fixture, firstSample.minusSeconds(300), null);
		for (int index = 0; index < 10; index++) {
			saveReading(fixture.collar(), fixture.farm(), assignment, firstSample.plusSeconds(index * 30L),
					"PHYSICAL", new BigDecimal("38.20"), new BigDecimal("50.00"));
		}
		TelemetryReading delayed = saveReading(
				fixture.collar(), fixture.farm(), assignment, Instant.now().minusSeconds(1800),
				"PHYSICAL", new BigDecimal("42.00"), new BigDecimal("50.00"));
		processingService.processReading(delayed.getReadingId());

		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/detections")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].historical").value(true))
				.andExpect(jsonPath("$.content[0].severity").value("INFORMATIONAL"))
				.andExpect(jsonPath("$.content[0].explanation")
						.value(org.hamcrest.Matchers.containsString("not raised as a current alert")));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_alerts WHERE farm_id = ?",
				Integer.class,
				fixture.farm().getId())).isZero();

		Fixture otherFarm = createFixture();
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/detections")
						.header("Authorization", otherFarm.token()))
				.andExpect(status().isForbidden());
		mockMvc.perform(get("/api/farms/%d/animals/%d/herd-guardian/baseline"
						.formatted(fixture.farm().getId(), fixture.animal().getId()))
						.header("Authorization", otherFarm.token()))
				.andExpect(status().isForbidden());
		mockMvc.perform(get("/api/farms/%d/smart-response/notifications".formatted(fixture.farm().getId()))
						.header("Authorization", otherFarm.token()))
				.andExpect(status().isForbidden());
	}

	@Test
	void missingSensorValuesAreExcludedFromBaselineSampleCounts() throws Exception {
		Fixture fixture = createFixture();
		Instant firstSample = Instant.now().minusSeconds(1200).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
		CollarAnimalAssignment assignment = addAssignment(fixture, firstSample.minusSeconds(60), null);
		for (int index = 0; index < 10; index++) {
			saveReading(
					fixture.collar(),
					fixture.farm(),
					assignment,
					firstSample.plusSeconds(index * 30L),
					"PHYSICAL",
					index < 8 ? new BigDecimal("38.20") : null,
					new BigDecimal("50.00"));
		}

		String baselineJson = mockMvc.perform(get("/api/farms/%d/animals/%d/herd-guardian/baseline"
						.formatted(fixture.farm().getId(), fixture.animal().getId()))
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andReturn()
				.getResponse()
				.getContentAsString();
		assertThat(com.jayway.jsonpath.JsonPath.<String>read(baselineJson, "$.status"))
				.isEqualTo("PARTIAL");
		List<Map<String, Object>> metrics =
				com.jayway.jsonpath.JsonPath.read(baselineJson, "$.metrics");
		Map<String, Object> temperature = findAllDayMetric(metrics, "TEMPERATURE_C");
		assertThat(temperature.get("sampleCount")).isEqualTo(8);
		assertThat(temperature.get("confidence")).isEqualTo("INSUFFICIENT_DATA");
		assertThat(temperature.get("confidenceBasis")).isEqualTo("SAMPLE_COUNT_ONLY");
		Map<String, Object> activity = findAllDayMetric(metrics, "ACTIVITY_PERCENT");
		assertThat(activity.get("sampleCount")).isEqualTo(10);
	}

	@Test
	void detectsGpsDisplacementAndUnusualMovementWithoutInventingValues() throws Exception {
		Fixture fixture = createFixture();
		Instant firstSample = Instant.now().minusSeconds(1800).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
		CollarAnimalAssignment assignment = addAssignment(fixture, firstSample.minusSeconds(600), null);
		for (int index = 0; index < 10; index++) {
			saveReading(
					fixture.collar(),
					fixture.farm(),
					assignment,
					firstSample.plusSeconds(index * 30L),
					"PHYSICAL",
					new BigDecimal("38.20"),
					new BigDecimal("50.00"),
					new BigDecimal("-25.123456"),
					new BigDecimal("28.123456"),
					"FIX_3D",
					"WALKING");
		}
		TelemetryReading observed = saveReading(
				fixture.collar(),
				fixture.farm(),
				assignment,
				Instant.now().minusSeconds(30),
				"PHYSICAL",
				new BigDecimal("38.20"),
				new BigDecimal("50.00"),
				new BigDecimal("-25.113456"),
				new BigDecimal("28.123456"),
				"FIX_3D",
				"ACTIVE");

		processingService.processReading(observed.getReadingId());

		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/detections")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(2))
				.andExpect(jsonPath("$.content[0].category").value("MOVEMENT_STATE_DEVIATION"))
				.andExpect(jsonPath("$.content[0].unit").value("state"))
				.andExpect(jsonPath("$.content[0].observedValue").value("ACTIVE"))
				.andExpect(jsonPath("$.content[0].expectedMedian")
						.value(org.hamcrest.Matchers.nullValue()))
				.andExpect(jsonPath("$.content[0].severity").value("MODERATE"))
				.andExpect(jsonPath("$.content[1].category").value("GPS_DISPLACEMENT_DEVIATION"))
				.andExpect(jsonPath("$.content[1].unit").value("m"));
	}

	@Test
	void intelligenceEndpointsRequireAuthentication() throws Exception {
		Fixture fixture = createFixture();
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/alerts"))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(get("/api/farms/%d/smart-response/notifications".formatted(fixture.farm().getId())))
				.andExpect(status().isUnauthorized());
	}

	private Fixture createFixture() {
		User owner = createUser("owner");
		Farm farm = farmService.createFarm(owner.getId(), "Herd Guardian farm " + UUID.randomUUID());
		Animal animal = animalRepository.saveAndFlush(new Animal(
				farm, "Animal " + UUID.randomUUID(), "CATTLE"));
		Collar collar = collarService.createCollar(
				owner.getId(),
				farm.getId(),
				animal.getId(),
				"PHYSICAL",
				"herd-guardian-" + UUID.randomUUID(),
				"Herd Guardian collar");
		return new Fixture(owner, farm, animal, collar, bearer(owner));
	}

	private User createUser(String prefix) {
		String suffix = UUID.randomUUID().toString();
		return userService.createUser(
				suffix + "@example.test", "test-password-hash", prefix + " " + suffix);
	}

	private String bearer(User user) {
		return "Bearer " + jwtTokenService.issueAccessToken(user).value();
	}

	private CollarAnimalAssignment addAssignment(Fixture fixture, Instant startedAt, Instant endedAt) {
		return assignmentRepository.saveAndFlush(new CollarAnimalAssignment(
				fixture.collar().getId(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				startedAt,
				endedAt));
	}

	private TelemetryReading saveReading(
			Collar collar,
			Farm farm,
			CollarAnimalAssignment assignment,
			Instant measuredAt,
			String origin,
			BigDecimal temperature,
			BigDecimal activity) {
		return saveReading(
				collar, farm, assignment, measuredAt, origin, temperature, activity,
				null, null, "NO_FIX", "WALKING");
	}

	private TelemetryReading saveReading(
			Collar collar,
			Farm farm,
			CollarAnimalAssignment assignment,
			Instant measuredAt,
			String origin,
			BigDecimal temperature,
			BigDecimal activity,
			BigDecimal latitude,
			BigDecimal longitude,
			String gpsFixStatus,
			String movementState) {
		return readingRepository.saveAndFlush(new TelemetryReading(
				UUID.randomUUID().toString(),
				collar.getId(),
				farm.getId(),
				assignment.getAssignmentId(),
				origin,
				measuredAt,
				measuredAt.plusSeconds(2),
				latitude,
				longitude,
				gpsFixStatus,
				activity,
				movementState,
				temperature,
				new BigDecimal("80.00"),
				"NORMAL",
				"CONNECTED",
				(short) -80,
				"OK",
				(short) 1));
	}

	private String alertPath(Long farmId, Long alertId, String action) {
		return INTELLIGENCE_PATH.formatted(farmId) + "/alerts/" + alertId + "/" + action;
	}

	private Map<String, Object> findAllDayMetric(
			List<Map<String, Object>> metrics, String metricName) {
		for (Map<String, Object> metric : metrics) {
			if (metricName.equals(metric.get("metric")) && metric.get("utcHour") == null) {
				return metric;
			}
		}
		throw new AssertionError("Expected all-day metric " + metricName);
	}

	private void processConcurrently(Long firstReadingId, Long secondReadingId) throws Exception {
		ExecutorService executor = Executors.newFixedThreadPool(2);
		CountDownLatch start = new CountDownLatch(1);
		try {
			var first = executor.submit(() -> {
				start.await();
				processingService.processReading(firstReadingId);
				return null;
			});
			var second = executor.submit(() -> {
				start.await();
				processingService.processReading(secondReadingId);
				return null;
			});
			start.countDown();
			first.get(30, TimeUnit.SECONDS);
			second.get(30, TimeUnit.SECONDS);
		} finally {
			executor.shutdownNow();
		}
	}

	private record Fixture(User owner, Farm farm, Animal animal, Collar collar, String token) {
	}

	@TestConfiguration(proxyBeanMethods = false)
	static class SmartResponseProviderTestConfiguration {

		@Bean
		SmartResponseDeliveryProvider retryableSmsProvider() {
			return new SmartResponseDeliveryProvider() {
				@Override
				public SmartResponseChannel channel() {
					return SmartResponseChannel.SMS;
				}

				@Override
				public SmartResponseDeliveryResult deliver(SmartResponseDelivery delivery) {
					throw new SmartResponseProviderException(true, "TEST_RETRYABLE");
				}
			};
		}
	}
}
