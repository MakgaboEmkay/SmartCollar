package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.HerdGuardianDetection;
import za.co.smartcollar.api.entity.SmartResponseNotification;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianDetectionRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.AnimalService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmMemberService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationStatus;

@SpringBootTest(properties =
		"spring.datasource.url=jdbc:h2:mem:smartcollar_smart_insights_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
class SmartInsightsIntegrationTest {

	private static final String INSIGHTS_PATH = "/api/farms/%d/smart-insights";
	private static final String PERIOD_FROM = "2026-11-30";
	private static final String PERIOD_TO = "2026-11-30";

	@Autowired
	private MockMvc mockMvc;

	@Autowired
	private UserService userService;

	@Autowired
	private FarmService farmService;

	@Autowired
	private FarmMemberService farmMemberService;

	@Autowired
	private AnimalService animalService;

	@Autowired
	private CollarService collarService;

	@Autowired
	private AnimalRepository animalRepository;

	@Autowired
	private CollarAnimalAssignmentRepository assignmentRepository;

	@Autowired
	private TelemetryReadingRepository readingRepository;

	@Autowired
	private HerdGuardianDetectionRepository detectionRepository;

	@Autowired
	private HerdGuardianAlertRepository alertRepository;

	@Autowired
	private SmartResponseNotificationRepository notificationRepository;

	@Autowired
	private JwtTokenService jwtTokenService;

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Test
	void analyticsSeparatesDataOriginsAndUsesInclusiveUtcDateBoundaries() throws Exception {
		Fixture fixture = createFixture("Analytics, \"farm\"");
		Animal simulatedAnimal = animalRepository.saveAndFlush(new Animal(
				fixture.farm(), "Simulated animal " + UUID.randomUUID(), "SHEEP"));
		Collar simulatedCollar = collarService.createCollar(
				fixture.owner().getId(),
				fixture.farm().getId(),
				simulatedAnimal.getId(),
				"SIMULATED",
				"insights-sim-" + UUID.randomUUID(),
				"Simulated collar");
		CollarAnimalAssignment simulatedAssignment = currentAssignment(simulatedCollar, fixture.farm());
		CollarAnimalAssignment physicalAssignment = currentAssignment(fixture.collar(), fixture.farm());

		saveReading(fixture, physicalAssignment, Instant.parse("2026-11-29T23:59:59.999Z"),
				"PHYSICAL", "LOW", new BigDecimal("10.00"), new BigDecimal("39.00"));
		saveReading(fixture, physicalAssignment, Instant.parse("2026-11-30T00:00:00Z"),
				"PHYSICAL", "NORMAL", new BigDecimal("40.00"), new BigDecimal("38.00"));
		saveReading(fixture, simulatedAssignment, Instant.parse("2026-11-30T23:59:59.999Z"),
				"SIMULATED", "NORMAL", new BigDecimal("80.00"), new BigDecimal("37.00"));

		mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()))
						.header("Authorization", fixture.token())
						.param("from", PERIOD_FROM)
						.param("to", PERIOD_TO))
				.andExpect(status().isOk())
				.andExpect(header().string("Cache-Control", "no-store"))
				.andExpect(jsonPath("$.farmId").value(fixture.farm().getId()))
				.andExpect(jsonPath("$.farmName").value("Analytics, \"farm\""))
				.andExpect(jsonPath("$.totalAnimals").value(2))
				.andExpect(jsonPath("$.telemetry.length()").value(2))
				.andExpect(jsonPath("$.collarCoverage.length()").value(2))
				.andExpect(jsonPath("$.telemetry[0].dataOrigin").value("PHYSICAL"))
				.andExpect(jsonPath("$.telemetry[0].readingCount").value(1))
				.andExpect(jsonPath("$.telemetry[0].animalsWithReadings").value(1))
				.andExpect(jsonPath("$.telemetry[0].animalsWithoutReadings").value(1))
				.andExpect(jsonPath("$.telemetry[0].averageActivityPercent").value(40.0))
				.andExpect(jsonPath("$.telemetry[1].dataOrigin").value("SIMULATED"))
				.andExpect(jsonPath("$.telemetry[1].readingCount").value(1))
				.andExpect(jsonPath("$.telemetryTrend.length()").value(2))
				.andExpect(jsonPath("$.telemetryTrend[0].date").value(PERIOD_FROM))
				.andExpect(jsonPath("$.comparison[0].currentTelemetryReadings").value(1))
				.andExpect(jsonPath("$.comparison[0].previousTelemetryReadings").value(1))
				.andExpect(jsonPath("$.limitations.length()").value(8));

		mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()))
						.header("Authorization", fixture.token())
						.param("from", PERIOD_FROM)
						.param("to", PERIOD_TO)
						.param("dataOrigin", "PHYSICAL"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.telemetry.length()").value(1))
				.andExpect(jsonPath("$.collarCoverage.length()").value(1))
				.andExpect(jsonPath("$.collarCoverage[0].dataOrigin").value("PHYSICAL"))
				.andExpect(jsonPath("$.telemetry[0].dataOrigin").value("PHYSICAL"))
				.andExpect(jsonPath("$.telemetry[0].readingCount").value(1))
				.andExpect(jsonPath("$.telemetryTrend.length()").value(1));

		mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()))
						.header("Authorization", fixture.token())
						.param("from", "2026-11-30")
						.param("to", "2026-11-29"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()))
						.header("Authorization", fixture.token())
						.param("from", "2025-01-01")
						.param("to", "2026-11-30"))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()))
						.header("Authorization", fixture.token())
						.param("dataOrigin", "UNKNOWN"))
				.andExpect(status().isBadRequest());
	}

	@Test
	void summarizesPersistedGuardianSmartCareAndSmartResponseDataAndExportsCsv() throws Exception {
		Fixture fixture = createFixture("SmartInsights report");
		CollarAnimalAssignment assignment = currentAssignment(fixture.collar(), fixture.farm());
		Instant measuredAt = Instant.parse("2026-11-30T12:00:00Z");
		TelemetryReading reading = saveReading(
				fixture,
				assignment,
				measuredAt,
				"PHYSICAL",
				"NORMAL",
				new BigDecimal("58.00"),
				new BigDecimal("38.10"));
		HerdGuardianDetection detection = detectionRepository.saveAndFlush(new HerdGuardianDetection(
				reading.getReadingId(),
				reading.getEventUuid(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				fixture.collar().getId(),
				"TEMPERATURE_HIGH",
				"40.00",
				"C",
				new BigDecimal("38.10"),
				new BigDecimal("37.00"),
				new BigDecimal("39.00"),
				new BigDecimal("1.90"),
				"HIGH",
				"HIGH",
				12,
				measuredAt,
				false,
				"Recorded statistical indicator"));
		HerdGuardianAlert alert = alertRepository.saveAndFlush(new HerdGuardianAlert(
				detection.getDetectionId(),
				detection.getCategory(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				fixture.collar().getId()));
		detection.attachToAlert(alert.getAlertId());
		detectionRepository.saveAndFlush(detection);
		jdbcTemplate.update(
				"UPDATE herd_guardian_alerts SET created_at = ? WHERE alert_id = ?",
				java.sql.Timestamp.from(measuredAt),
				alert.getAlertId());
		jdbcTemplate.update("""
				INSERT INTO herd_guardian_ml_assessments
					(reading_id, event_uuid, farm_id, animal_id, collar_id, assignment_id,
					 status, anomaly_score, risk_category, data_origin,
					 measured_at, received_at, assessed_at)
				VALUES (?, ?, ?, ?, ?, ?, 'COMPLETED', 0.42, 'ANOMALOUS_PATTERN', 'PHYSICAL', ?, ?, ?)
				""",
				reading.getReadingId(),
				reading.getEventUuid(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				fixture.collar().getId(),
				assignment.getAssignmentId(),
				java.sql.Timestamp.from(measuredAt),
				java.sql.Timestamp.from(measuredAt.plusSeconds(5)),
				java.sql.Timestamp.from(measuredAt.plusSeconds(10)));
		SmartResponseNotification notification = notificationRepository.saveAndFlush(
				new SmartResponseNotification(
						alert.getAlertId(),
						fixture.farm().getId(),
						fixture.owner().getId(),
						SmartResponseChannel.IN_APP,
						SmartResponseNotificationStatus.AVAILABLE,
						0,
						alert.getAlertId() + ":" + fixture.owner().getId() + ":INSIGHTS",
						measuredAt));
		jdbcTemplate.update(
				"UPDATE smart_response_notifications SET created_at = ? WHERE notification_id = ?",
				java.sql.Timestamp.from(measuredAt),
				notification.getNotificationId());

		String healthPath = "/api/farms/%d/animals/%d/health"
				.formatted(fixture.farm().getId(), fixture.animal().getId());
		mockMvc.perform(put(healthPath + "/profile")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"healthStatus":"UNDER_CARE","healthNotes":"User recorded",
								 "knownAllergies":null,"healthConsiderations":null,
								 "lastReviewedAt":null,"nextReviewAt":null}
								"""))
				.andExpect(status().isOk());
		mockMvc.perform(post(healthPath + "/records")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"title":"Farmer note","summary":"Observed and recorded",
								 "occurredAt":"2026-11-30T11:00:00Z"}
								"""))
				.andExpect(status().isCreated());
		mockMvc.perform(post(healthPath + "/vaccinations")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"vaccinationName":"Recorded vaccine","administeredOn":"2026-11-01",
								 "nextDueOn":"2026-11-29"}
								"""))
				.andExpect(status().isCreated());
		mockMvc.perform(post(healthPath + "/treatments")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"treatmentReason":"User supplied reason",
								 "treatmentDescription":"User supplied treatment",
								 "startedOn":"2026-11-15","endedOn":null}
								"""))
				.andExpect(status().isCreated());
		mockMvc.perform(post(healthPath + "/veterinary-visits")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"visitReason":"Recorded visit","visitedOn":"2026-11-30",
								 "followUpOn":"2026-12-05"}
								"""))
				.andExpect(status().isCreated());

		mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()))
						.header("Authorization", fixture.token())
						.param("from", PERIOD_FROM)
						.param("to", PERIOD_TO)
						.param("dataOrigin", "PHYSICAL"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.detections[0].category").value("TEMPERATURE_HIGH"))
				.andExpect(jsonPath("$.alerts[0].state").value("ACTIVE"))
				.andExpect(jsonPath("$.mlAssessments[0].status").value("COMPLETED"))
				.andExpect(jsonPath("$.mlAssessments[0].averageAnomalyScore").value(0.42))
				.andExpect(jsonPath("$.smartCare.healthProfileCount").value(1))
				.andExpect(jsonPath("$.smartCare.vaccinationRecordCount").value(1))
				.andExpect(jsonPath("$.smartCare.overdueVaccinationsAsOfPeriodEnd").value(1))
				.andExpect(jsonPath("$.smartCare.treatmentRecordCount").value(1))
				.andExpect(jsonPath("$.smartCare.activeTreatmentsAsOfPeriodEnd").value(1))
				.andExpect(jsonPath("$.smartCare.veterinaryVisitCount").value(1))
				.andExpect(jsonPath("$.smartCare.pendingReminders").value(2))
				.andExpect(jsonPath("$.smartCare.overdueRemindersAsOfPeriodEnd").value(1))
				.andExpect(jsonPath("$.smartResponse[0].channel").value("IN_APP"))
				.andExpect(jsonPath("$.smartResponse[0].notificationCount").value(1))
				.andExpect(jsonPath("$.smartResponseIncidents[0].incidentCount").value(1))
				.andExpect(jsonPath("$.smartResponseIncidents[0].dataOrigin").value("PHYSICAL"));

		MvcResult csv = mockMvc.perform(get(INSIGHTS_PATH.formatted(fixture.farm().getId()) + "/report.csv")
						.header("Authorization", fixture.token())
						.param("from", PERIOD_FROM)
						.param("to", PERIOD_TO))
				.andExpect(status().isOk())
				.andExpect(header().string("Content-Type", "text/csv;charset=UTF-8"))
				.andExpect(header().string("Content-Disposition",
						org.hamcrest.Matchers.containsString(".csv")))
				.andExpect(header().string("Cache-Control", "no-store"))
				.andReturn();
		String csvBody = csv.getResponse().getContentAsString();
		assertThat(csvBody).contains("2026-11-30", "PHYSICAL", "average_anomaly_score",
				"score only; not a probability or diagnosis", "reminders", "SMART_RESPONSE_INCIDENTS");
	}

	@Test
	void emptyFarmIsAuthorizedAndFarmIsolationAndAuthenticationAreEnforced() throws Exception {
		Fixture fixture = createFixture("Empty farm");
		User outsider = createUser();
		String path = INSIGHTS_PATH.formatted(fixture.farm().getId());

		mockMvc.perform(get(path).header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalAnimals").value(1))
				.andExpect(jsonPath("$.telemetry.length()").value(0))
				.andExpect(jsonPath("$.detections.length()").value(0))
				.andExpect(jsonPath("$.smartCare.healthProfileCount").value(0));
		mockMvc.perform(get(path).header("Authorization", bearer(outsider)))
				.andExpect(status().isForbidden());
		mockMvc.perform(get(path))
				.andExpect(status().isUnauthorized());
	}

	private Fixture createFixture(String farmName) {
		User owner = createUser();
		Farm farm = farmService.createFarm(owner.getId(), farmName);
		Animal animal = animalService.createAnimal(
				owner.getId(), farm.getId(), "Animal " + UUID.randomUUID(), "CATTLE",
				"tag-" + UUID.randomUUID());
		Collar collar = collarService.createCollar(
				owner.getId(),
				farm.getId(),
				animal.getId(),
				"PHYSICAL",
				"insights-physical-" + UUID.randomUUID(),
				"Physical collar");
		return new Fixture(owner, farm, animal, collar, bearer(owner));
	}

	private CollarAnimalAssignment currentAssignment(Collar collar, Farm farm) {
		return assignmentRepository.findFirstByCollarIdAndFarmIdAndEndedAtIsNull(collar.getId(), farm.getId())
				.orElseThrow();
	}

	private TelemetryReading saveReading(
			Fixture fixture,
			CollarAnimalAssignment assignment,
			Instant measuredAt,
			String origin,
			String batteryCondition,
			BigDecimal activity,
			BigDecimal temperature) {
		return readingRepository.saveAndFlush(new TelemetryReading(
				UUID.randomUUID().toString(),
				assignment.getCollarId(),
				fixture.farm().getId(),
				assignment.getAssignmentId(),
				origin,
				measuredAt,
				measuredAt.plusSeconds(2),
				null,
				null,
				"NO_FIX",
				activity,
				"WALKING",
				temperature,
				new BigDecimal("70.00"),
				batteryCondition,
				"CONNECTED",
				(short) -80,
				"OK",
				(short) 1));
	}

	private User createUser() {
		String suffix = UUID.randomUUID().toString();
		return userService.createUser(
				suffix + "@example.test", "test-password-hash", "SmartInsights " + suffix);
	}

	private String bearer(User user) {
		return "Bearer " + jwtTokenService.issueAccessToken(user).value();
	}

	private record Fixture(User owner, Farm farm, Animal animal, Collar collar, String token) {
	}
}
