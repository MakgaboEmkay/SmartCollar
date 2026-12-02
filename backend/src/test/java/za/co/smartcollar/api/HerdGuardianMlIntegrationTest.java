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
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.herdguardian.HerdGuardianProcessingService;
import za.co.smartcollar.api.herdguardian.ml.MlFeatureDeviation;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceGateway;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome.Status;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceResponse;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;

@SpringBootTest(properties = {
		"spring.datasource.url=jdbc:h2:mem:smartcollar_herd_guardian_ml_test;MODE=MySQL;DB_CLOSE_DELAY=-1",
		"smartcollar.ml.enabled=true",
		"smartcollar.ml.service-api-key=ml-test-key-only",
		"smartcollar.ml.minimum-history-samples=10",
		"smartcollar.ml.minimum-history-days=7",
		"smartcollar.ml.minimum-training-samples=64"
})
@AutoConfigureMockMvc
@Import(HerdGuardianMlIntegrationTest.MlGatewayTestConfiguration.class)
class HerdGuardianMlIntegrationTest {

	private static final String INTELLIGENCE_PATH = "/api/farms/%d/herd-guardian";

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
	private TestMlInferenceGateway mlGateway;

	@Autowired
	private ObjectMapper objectMapper;

	@Test
	void mlAnomalyEvidenceIsPersistedOnceAndUsesExistingAlertLifecycle() throws Exception {
		Fixture fixture = createFixture();
		Instant now = Instant.now().minusSeconds(1);
		CollarAnimalAssignment assignment = addAssignment(fixture, now.minusSeconds(20 * 86400L), null);
		for (int index = 0; index < 10; index++) {
			saveReading(
					fixture,
					assignment,
					now.minusSeconds((10L - index) * 86400L),
					"PHYSICAL",
					new BigDecimal("38.20"),
					new BigDecimal("50.00"));
		}

		TelemetryReading first = saveReading(
				fixture, assignment, Instant.now().minusSeconds(30), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));
		mlGateway.setOutcome(first.getReadingId(), readyOutcome(first, fixture.animal().getId()));
		processingService.processReading(first.getReadingId());
		processingService.processReading(first.getReadingId());

		assertThat(mlGateway.callsFor(first.getReadingId())).isEqualTo(1);
		mockMvc.perform(get(assessmentPath(fixture, first))
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("COMPLETED"))
				.andExpect(jsonPath("$.modelVersion").value("if-v1-0123456789abcdef"))
				.andExpect(jsonPath("$.riskCategory").value("ANOMALOUS_PATTERN"))
				.andExpect(jsonPath("$.anomalyScore").value(0.42))
				.andExpect(jsonPath("$.calibratedProbability").value(false))
				.andExpect(jsonPath("$.dataOrigin").value("PHYSICAL"))
				.andExpect(jsonPath("$.trainingDataOrigin").value("PHYSICAL"))
				.andExpect(jsonPath("$.featureDeviations[0].feature").value("activityPercent"));
		mockMvc.perform(get(INTELLIGENCE_PATH.formatted(fixture.farm().getId()) + "/detections")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].category").value("ML_ANOMALY"))
				.andExpect(jsonPath("$.content[0].source").value("MACHINE_LEARNING"))
				.andExpect(jsonPath("$.content[0].mlAssessment.anomalyScore").value(0.42))
				.andExpect(jsonPath("$.content[0].mlAssessment.calibratedProbability").value(false));

		TelemetryReading second = saveReading(
				fixture, assignment, Instant.now().minusSeconds(20), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));
		mlGateway.setOutcome(second.getReadingId(), readyOutcome(second, fixture.animal().getId()));
		processingService.processReading(second.getReadingId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_alerts WHERE farm_id = ? AND state IN ('ACTIVE', 'ACKNOWLEDGED')",
				Integer.class,
				fixture.farm().getId())).isEqualTo(1);
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(DISTINCT alert_id) FROM herd_guardian_detections "
						+ "WHERE farm_id = ? AND category = 'ML_ANOMALY'",
				Integer.class,
				fixture.farm().getId())).isEqualTo(1);

		long alertId = jdbcTemplate.queryForObject(
				"SELECT alert_id FROM herd_guardian_alerts WHERE farm_id = ? "
						+ "AND state IN ('ACTIVE', 'ACKNOWLEDGED')",
				Long.class,
				fixture.farm().getId());
		mockMvc.perform(post(alertPath(fixture, alertId, "acknowledge"))
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"note\":\"Reviewed ML indicator\"}"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.state").value("ACKNOWLEDGED"));
		mockMvc.perform(post(alertPath(fixture, alertId, "resolve"))
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("{\"note\":\"Follow-up complete\"}"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.state").value("RESOLVED"));

		TelemetryReading later = saveReading(
				fixture, assignment, Instant.now().minusSeconds(10), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));
		mlGateway.setOutcome(later.getReadingId(), readyOutcome(later, fixture.animal().getId()));
		processingService.processReading(later.getReadingId());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_alerts WHERE farm_id = ?",
				Integer.class,
				fixture.farm().getId())).isEqualTo(2);
	}

	@Test
	void mlAssessmentHistoryIncludesEveryStatusAndSupportsFiltersAndPagination() throws Exception {
		Fixture fixture = createFixture();
		Instant reference = Instant.now().minusSeconds(1);
		CollarAnimalAssignment assignment = addAssignment(
				fixture, reference.minusSeconds(30 * 86400L), null);
		addHistory(fixture, assignment, reference);

		List<Status> unavailableStatuses = List.of(
				Status.INSUFFICIENT_HISTORY,
				Status.MODEL_NOT_READY,
				Status.MODEL_STALE,
				Status.SERVICE_UNAVAILABLE,
				Status.INVALID_RESPONSE);
		List<TelemetryReading> readings = new java.util.ArrayList<>();
		TelemetryReading normalReading = saveReading(
				fixture, assignment, reference.minusSeconds(70), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));
		readings.add(normalReading);
		mlGateway.setOutcome(normalReading.getReadingId(),
				readyOutcome(normalReading, fixture.animal().getId(), "NO_ANOMALY_FLAG"));
		TelemetryReading anomalousReading = saveReading(
				fixture, assignment, reference.minusSeconds(60), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));
		readings.add(anomalousReading);
		mlGateway.setOutcome(anomalousReading.getReadingId(),
				readyOutcome(anomalousReading, fixture.animal().getId()));

		for (int index = 0; index < unavailableStatuses.size(); index++) {
			Status status = unavailableStatuses.get(index);
			TelemetryReading reading = saveReading(
					fixture, assignment, reference.minusSeconds(50 - index * 10L), "PHYSICAL",
					new BigDecimal("38.20"), new BigDecimal("50.00"));
			readings.add(reading);
			mlGateway.setOutcome(
					reading.getReadingId(),
					MlInferenceOutcome.unavailable(status, status.name()));
		}
		readings.forEach(reading -> processingService.processReading(reading.getReadingId()));

		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_detections WHERE reading_id = ? "
						+ "AND category = 'ML_ANOMALY'",
				Integer.class,
				normalReading.getReadingId())).isZero();
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_ml_assessments WHERE reading_id = ?",
				Integer.class,
				normalReading.getReadingId())).isEqualTo(1);

		String historyPath = INTELLIGENCE_PATH.formatted(fixture.farm().getId())
				+ "/ml-assessments";
		mockMvc.perform(get(historyPath)
						.queryParam("page", "0")
						.queryParam("size", "3")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(7))
				.andExpect(jsonPath("$.content.length()").value(3))
				.andExpect(jsonPath("$.content[0].status").value("INVALID_RESPONSE"))
				.andExpect(jsonPath("$.content[1].status").value("SERVICE_UNAVAILABLE"))
				.andExpect(jsonPath("$.content[2].status").value("MODEL_STALE"));
		mockMvc.perform(get(historyPath)
						.queryParam("page", "1")
						.queryParam("size", "3")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content[0].status").value("MODEL_NOT_READY"))
				.andExpect(jsonPath("$.content[1].status").value("INSUFFICIENT_HISTORY"))
				.andExpect(jsonPath("$.content[2].status").value("COMPLETED"))
				.andExpect(jsonPath("$.content[2].riskCategory").value("ANOMALOUS_PATTERN"));
		mockMvc.perform(get(historyPath)
						.queryParam("page", "2")
						.queryParam("size", "3")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content.length()").value(1))
				.andExpect(jsonPath("$.content[0].status").value("COMPLETED"))
				.andExpect(jsonPath("$.content[0].riskCategory").value("NO_ANOMALY_FLAG"));
		mockMvc.perform(get(historyPath)
						.queryParam("status", "COMPLETED")
						.queryParam("animalId", fixture.animal().getId().toString())
						.queryParam("from", normalReading.getMeasuredAt().minusSeconds(1).toString())
						.queryParam("to", normalReading.getMeasuredAt().plusSeconds(1).toString())
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].readingId").value(normalReading.getReadingId()))
				.andExpect(jsonPath("$.content[0].riskCategory").value("NO_ANOMALY_FLAG"));
		mockMvc.perform(get(historyPath)
						.queryParam("status", "SERVICE_UNAVAILABLE")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].failureCode").value("SERVICE_UNAVAILABLE"));
		mockMvc.perform(get(historyPath)
						.queryParam("status", "NOT_A_STATUS")
						.header("Authorization", fixture.token()))
				.andExpect(status().isBadRequest());
		mockMvc.perform(get(historyPath)
						.header("Authorization", fixture.token())
						.queryParam("animalId", "999999999"))
				.andExpect(status().isNotFound());

		Fixture otherFarm = createFixture();
		mockMvc.perform(get(historyPath)
						.header("Authorization", otherFarm.token()))
				.andExpect(status().isForbidden());
		String otherFarmHistory = INTELLIGENCE_PATH.formatted(otherFarm.farm().getId())
				+ "/ml-assessments";
		mockMvc.perform(get(otherFarmHistory)
						.header("Authorization", otherFarm.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(0));
	}

	@Test
	void insufficientHistoryIsExplicitAndSimulatedTelemetryNeverReachesMl() throws Exception {
		Fixture fixture = createFixture();
		CollarAnimalAssignment assignment = addAssignment(
				fixture, Instant.now().minusSeconds(3600), null);
		TelemetryReading physical = saveReading(
				fixture, assignment, Instant.now().minusSeconds(20), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));

		processingService.processReading(physical.getReadingId());

		mockMvc.perform(get(assessmentPath(fixture, physical))
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("INSUFFICIENT_HISTORY"))
				.andExpect(jsonPath("$.riskCategory").doesNotExist())
				.andExpect(jsonPath("$.explanation")
						.value(org.hamcrest.Matchers.containsString("not yet have sufficient")));
		assertThat(mlGateway.callsFor(physical.getReadingId())).isZero();

		TelemetryReading simulated = saveReading(
				fixture, assignment, Instant.now().minusSeconds(10), "SIMULATED",
				new BigDecimal("90.00"), new BigDecimal("5.00"));
		processingService.processReading(simulated.getReadingId());
		assertThat(mlGateway.callsFor(simulated.getReadingId())).isZero();
		mockMvc.perform(get(assessmentPath(fixture, simulated))
						.header("Authorization", fixture.token()))
				.andExpect(status().isNotFound());
	}

	@Test
	void serviceFailureIsPersistedWithoutBreakingRulesAndFarmAuthorizationIsPreserved() throws Exception {
		Fixture fixture = createFixture();
		Instant now = Instant.now().minusSeconds(1);
		CollarAnimalAssignment assignment = addAssignment(fixture, now.minusSeconds(20 * 86400L), null);
		addHistory(fixture, assignment, now);
		TelemetryReading reading = saveReading(
				fixture, assignment, Instant.now().minusSeconds(20), "PHYSICAL",
				new BigDecimal("38.20"), new BigDecimal("50.00"));
		mlGateway.setOutcome(reading.getReadingId(),
				MlInferenceOutcome.unavailable(Status.SERVICE_UNAVAILABLE, "SERVICE_UNAVAILABLE"));

		processingService.processReading(reading.getReadingId());

		mockMvc.perform(get(assessmentPath(fixture, reading))
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("SERVICE_UNAVAILABLE"))
				.andExpect(jsonPath("$.modelVersion").doesNotExist())
				.andExpect(jsonPath("$.explanation")
						.value(org.hamcrest.Matchers.containsString("statistical monitoring continues")));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_detections WHERE reading_id = ? AND category = 'ML_ANOMALY'",
				Integer.class,
				reading.getReadingId())).isZero();

		Fixture otherFarm = createFixture();
		mockMvc.perform(get(assessmentPath(fixture, reading))
						.header("Authorization", otherFarm.token()))
				.andExpect(status().isForbidden());
	}

	@Test
	void processingUsesTheReadingHistoricalAssignmentInsteadOfCurrentCollarAnimal() throws Exception {
		Fixture fixture = createFixture();
		Animal currentAnimal = animalRepository.saveAndFlush(new Animal(
				fixture.farm(), "Current " + UUID.randomUUID(), "CATTLE"));
		Instant now = Instant.now();
		Instant assignmentEndedAt = now.minusSeconds(86400L);
		CollarAnimalAssignment historicalAssignment = addAssignment(
				fixture, now.minusSeconds(30 * 86400L), assignmentEndedAt);
		assignmentRepository.saveAndFlush(new CollarAnimalAssignment(
				fixture.collar().getId(),
				fixture.farm().getId(),
				currentAnimal.getId(),
				now,
				null));
		Instant sampleBase = now.minusSeconds(20 * 86400L);
		for (int index = 0; index < 10; index++) {
			saveReading(
					fixture,
					historicalAssignment,
					sampleBase.plusSeconds(index * 86400L),
					"PHYSICAL",
					new BigDecimal("38.20"),
					new BigDecimal("50.00"));
		}
		TelemetryReading historical = saveReading(
				fixture,
				historicalAssignment,
				now.minusSeconds(10 * 86400L),
				"PHYSICAL",
				new BigDecimal("38.20"),
				new BigDecimal("50.00"));
		mlGateway.setOutcome(historical.getReadingId(),
				readyOutcome(historical, fixture.animal().getId()));

		processingService.processReading(historical.getReadingId());

		mockMvc.perform(get(assessmentPath(fixture, historical))
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.animalId").value(fixture.animal().getId()))
				.andExpect(jsonPath("$.assignmentId").value(historicalAssignment.getAssignmentId()))
				.andExpect(jsonPath("$.status").value("COMPLETED"));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM herd_guardian_alerts WHERE farm_id = ?",
				Integer.class,
				fixture.farm().getId())).isZero();
	}

	private Fixture createFixture() {
		User owner = userService.createUser(
				UUID.randomUUID() + "@example.test", "test-password-hash", "ML owner");
		Farm farm = farmService.createFarm(owner.getId(), "ML farm " + UUID.randomUUID());
		Animal animal = animalRepository.saveAndFlush(new Animal(
				farm, "Animal " + UUID.randomUUID(), "CATTLE"));
		Collar collar = collarService.createCollar(
				owner.getId(),
				farm.getId(),
				null,
				"PHYSICAL",
				"ml-collar-" + UUID.randomUUID(),
				"ML test collar");
		return new Fixture(owner, farm, animal, collar, bearer(owner));
	}

	private CollarAnimalAssignment addAssignment(Fixture fixture, Instant startedAt, Instant endedAt) {
		return assignmentRepository.saveAndFlush(new CollarAnimalAssignment(
				fixture.collar().getId(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				startedAt,
				endedAt));
	}

	private void addHistory(Fixture fixture, CollarAnimalAssignment assignment, Instant reference) {
		for (int index = 0; index < 10; index++) {
			saveReading(
					fixture,
					assignment,
					reference.minusSeconds((10L - index) * 86400L),
					"PHYSICAL",
					new BigDecimal("38.20"),
					new BigDecimal("50.00"));
		}
	}

	private TelemetryReading saveReading(
			Fixture fixture,
			CollarAnimalAssignment assignment,
			Instant measuredAt,
			String origin,
			BigDecimal temperature,
			BigDecimal activity) {
		return readingRepository.saveAndFlush(new TelemetryReading(
				UUID.randomUUID().toString(),
				fixture.collar().getId(),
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
				new BigDecimal("80.00"),
				"NORMAL",
				"CONNECTED",
				(short) -80,
				"OK",
				(short) 1));
	}

	private MlInferenceOutcome readyOutcome(TelemetryReading reading, Long animalId) {
		return readyOutcome(reading, animalId, "ANOMALOUS_PATTERN");
	}

	private MlInferenceOutcome readyOutcome(
			TelemetryReading reading, Long animalId, String riskCategory) {
		Instant trainedAt = Instant.now().minusSeconds(60);
		List<MlFeatureDeviation> deviations = List.of(new MlFeatureDeviation(
				"activityPercent",
				"%",
				objectMapper.valueToTree(50.0),
				new BigDecimal("35.0"),
				new BigDecimal("15.0"),
				new BigDecimal("1.2"),
				false,
				BigDecimal.ZERO,
				null,
				false));
		MlInferenceResponse response = new MlInferenceResponse(
				animalId,
				reading.getFarmId(),
				reading.getCollarId(),
				reading.getAssignmentId(),
				UUID.fromString(reading.getEventUuid()),
				"if-v1-0123456789abcdef",
				trainedAt,
				trainedAt.minusSeconds(86400),
				trainedAt,
				riskCategory.equals("ANOMALOUS_PATTERN")
						? new BigDecimal("0.42") : new BigDecimal("0.02"),
				riskCategory,
				deviations,
				"The individual-animal model marked this reading as unusual; this is not a diagnosis.",
				new MlInferenceResponse.Uncertainty(false, "Score is not a probability.", 100),
				new MlInferenceResponse.Provenance(
						"PHYSICAL",
						"PHYSICAL",
						"sha256:" + "a".repeat(64),
						reading.getMeasuredAt(),
						reading.getReceivedAt(),
						reading.getAssignmentId(),
						reading.getCollarId(),
						false));
		return MlInferenceOutcome.completed(response);
	}

	private String assessmentPath(Fixture fixture, TelemetryReading reading) {
		return INTELLIGENCE_PATH.formatted(fixture.farm().getId())
				+ "/ml-assessments/" + reading.getReadingId();
	}

	private String alertPath(Fixture fixture, long alertId, String action) {
		return INTELLIGENCE_PATH.formatted(fixture.farm().getId())
				+ "/alerts/" + alertId + "/" + action;
	}

	private String bearer(User user) {
		return "Bearer " + jwtTokenService.issueAccessToken(user).value();
	}

	private record Fixture(User owner, Farm farm, Animal animal, Collar collar, String token) {
	}

	@TestConfiguration(proxyBeanMethods = false)
	static class MlGatewayTestConfiguration {

		@Bean
		@Primary
		TestMlInferenceGateway testMlInferenceGateway() {
			return new TestMlInferenceGateway();
		}
	}

	static class TestMlInferenceGateway implements MlInferenceGateway {

		private final Map<Long, MlInferenceOutcome> outcomes = new ConcurrentHashMap<>();
		private final Map<Long, AtomicInteger> calls = new ConcurrentHashMap<>();

		void setOutcome(Long readingId, MlInferenceOutcome outcome) {
			outcomes.put(readingId, outcome);
		}

		int callsFor(Long readingId) {
			return calls.getOrDefault(readingId, new AtomicInteger()).get();
		}

		@Override
		public MlInferenceOutcome infer(TelemetryReading reading, Long animalId) {
			calls.computeIfAbsent(reading.getReadingId(), ignored -> new AtomicInteger()).incrementAndGet();
			return outcomes.getOrDefault(
					reading.getReadingId(),
					MlInferenceOutcome.unavailable(Status.SERVICE_UNAVAILABLE, "SERVICE_UNAVAILABLE"));
		}
	}
}
