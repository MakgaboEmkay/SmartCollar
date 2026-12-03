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
import java.util.regex.Matcher;
import java.util.regex.Pattern;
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
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianDetectionRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.security.JwtTokenService;
import za.co.smartcollar.api.service.AnimalService;
import za.co.smartcollar.api.service.CollarService;
import za.co.smartcollar.api.service.FarmMemberService;
import za.co.smartcollar.api.service.FarmService;
import za.co.smartcollar.api.service.UserService;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:smartcollar_smart_care_test;MODE=MySQL;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
class SmartCareIntegrationTest {

	private static final String HEALTH_PATH = "/api/farms/%d/animals/%d/health";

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
	private JwtTokenService jwtTokenService;

	@Autowired
	private CollarAnimalAssignmentRepository assignmentRepository;

	@Autowired
	private TelemetryReadingRepository readingRepository;

	@Autowired
	private HerdGuardianDetectionRepository detectionRepository;

	@Autowired
	private HerdGuardianAlertRepository alertRepository;

	@Autowired
	private JdbcTemplate jdbcTemplate;

	@Test
	void managesProfileAndHistoryWithFarmAndRoleAuthorization() throws Exception {
		Fixture fixture = createFixture();
		User viewer = createUser();
		farmMemberService.addMember(fixture.owner().getId(), fixture.farm().getId(), viewer.getId(), "VIEWER");

		String profileJson = """
				{
				  "healthStatus":"UNDER_CARE",
				  "healthNotes":"Review recorded by farm staff",
				  "knownAllergies":"None recorded",
				  "healthConsiderations":"Needs observation",
				  "lastReviewedAt":"2026-01-01T10:00:00Z",
				  "nextReviewAt":"2026-02-01T10:00:00Z"
				}
				""";
		mockMvc.perform(put(healthPath(fixture) + "/profile")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content(profileJson))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.animalId").value(fixture.animal().getId()))
				.andExpect(jsonPath("$.healthStatus").value("UNDER_CARE"))
				.andExpect(header().string("Cache-Control", "no-store"));

		mockMvc.perform(get(healthPath(fixture) + "/profile")
						.header("Authorization", bearer(viewer)))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.healthNotes").value("Review recorded by farm staff"));
		mockMvc.perform(put(healthPath(fixture) + "/profile")
						.header("Authorization", bearer(viewer))
						.contentType(MediaType.APPLICATION_JSON)
						.content(profileJson))
				.andExpect(status().isForbidden());

		MvcResult createdRecord = mockMvc.perform(post(healthPath(fixture) + "/records")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"title":"Health review","summary":"Farmer-entered note",
								 "occurredAt":"2026-01-05T12:00:00Z"}
								"""))
				.andExpect(status().isCreated())
				.andReturn();
		Long recordId = numberProperty(createdRecord.getResponse().getContentAsString(), "recordId");
		mockMvc.perform(get(healthPath(fixture) + "/records")
						.header("Authorization", fixture.token())
						.param("page", "0").param("size", "1"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].recordId").value(recordId));
		mockMvc.perform(get(healthPath(fixture) + "/records/" + recordId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.title").value("Health review"));

		Farm otherFarm = farmService.createFarm(fixture.owner().getId(), "Other farm " + UUID.randomUUID());
		Animal otherAnimal = animalService.createAnimal(
				fixture.owner().getId(), otherFarm.getId(), "Other animal", "CATTLE", "tag-" + UUID.randomUUID());
		mockMvc.perform(get(healthPath(otherFarm.getId(), otherAnimal.getId()) + "/records/" + recordId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isNotFound());
	}

	@Test
	void managesVaccinationTreatmentRevisionsVisitsAndReminderLifecycle() throws Exception {
		Fixture fixture = createFixture();
		String path = healthPath(fixture);

		MvcResult vaccinationResult = mockMvc.perform(post(path + "/vaccinations")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"vaccinationName":"Example vaccine","vaccinationType":"ROUTINE",
								 "administeredOn":"2026-01-01","nextDueOn":"2030-01-01",
								 "productDetails":"Product details","administeredBy":"Farm manager",
								 "notes":"Recorded by user","supportingReference":"REF-1"}
								"""))
				.andExpect(status().isCreated())
				.andExpect(jsonPath("$.administrationStatus").value("COMPLETED"))
				.andExpect(jsonPath("$.nextDueStatus").value("UPCOMING"))
				.andReturn();
		Long vaccinationId = numberProperty(
				vaccinationResult.getResponse().getContentAsString(), "recordId");
		mockMvc.perform(get(path + "/vaccinations/" + vaccinationId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.vaccinationName").value("Example vaccine"));

		MvcResult treatmentResult = mockMvc.perform(post(path + "/treatments")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"treatmentReason":"Reason provided by farmer",
								 "treatmentDescription":"Treatment details entered by user",
								 "medicationName":"Recorded medicine","dosage":"As directed by veterinarian",
								 "administrationRoute":"Oral","frequency":"Recorded schedule",
								 "startedOn":"2026-01-01","endedOn":null,
								 "outcome":null,"notes":"Initial note","administeredBy":"Farm manager"}
								"""))
				.andExpect(status().isCreated())
				.andReturn();
		Long treatmentId = numberProperty(treatmentResult.getResponse().getContentAsString(), "recordId");

		mockMvc.perform(put(path + "/treatments/" + treatmentId)
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"treatmentReason":"Updated reason",
								 "treatmentDescription":"Updated treatment details",
								 "medicationName":"Updated medicine","dosage":null,
								 "administrationRoute":null,"frequency":null,
								 "startedOn":"2026-01-01","endedOn":"2026-01-03",
								 "outcome":"Completed as recorded","notes":null,"administeredBy":"Veterinarian"}
								"""))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.treatmentDescription").value("Updated treatment details"));
		mockMvc.perform(get(path + "/treatments/" + treatmentId + "/revisions")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1))
				.andExpect(jsonPath("$.content[0].revisionNumber").value(1))
				.andExpect(jsonPath("$.content[0].previousValuesJson")
						.value(org.hamcrest.Matchers.containsString("Treatment details entered by user")));

		MvcResult visitResult = mockMvc.perform(post(path + "/veterinary-visits")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"veterinarianName":"Dr Example","practiceName":"Example practice",
								 "visitReason":"Follow-up","clinicalNotes":"Notes entered by farmer",
								 "findings":"Veterinarian supplied finding",
								 "recommendations":"Veterinarian supplied recommendation",
								 "visitedOn":"2026-01-04","followUpOn":"2030-01-05",
								 "relatedRecordIds":[%d,%d]}
								""".formatted(treatmentId, vaccinationId)))
				.andExpect(status().isCreated())
				.andExpect(jsonPath("$.relatedRecordIds.length()").value(2))
				.andReturn();
		Long visitId = numberProperty(visitResult.getResponse().getContentAsString(), "recordId");
		mockMvc.perform(get(path + "/veterinary-visits/" + visitId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.relatedRecordIds.length()").value(2));

		mockMvc.perform(get(path + "/reminders")
						.header("Authorization", fixture.token())
						.param("reminderType", "TREATMENT_FOLLOW_UP")
						.param("status", "PENDING"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1));

		String dueAt = Instant.now().minusSeconds(30).toString();
		MvcResult reminderResult = mockMvc.perform(post(path + "/reminders")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"reminderType":"HEALTH_REVIEW","title":"Review due",
								 "details":"Manual reminder","dueAt":"%s"}
								""".formatted(dueAt)))
				.andExpect(status().isCreated())
				.andExpect(jsonPath("$.status").value("OVERDUE"))
				.andReturn();
		Long reminderId = numberProperty(reminderResult.getResponse().getContentAsString(), "reminderId");
		mockMvc.perform(get(path + "/reminders/" + reminderId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("OVERDUE"));
		mockMvc.perform(get(path + "/reminders")
						.header("Authorization", fixture.token())
						.param("status", "OVERDUE"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.totalElements").value(1));
		mockMvc.perform(get(path + "/reminders")
						.header("Authorization", fixture.token())
						.param("status", "PENDING"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.content[*].status")
						.value(org.hamcrest.Matchers.everyItem(org.hamcrest.Matchers.is("PENDING"))));
		mockMvc.perform(post(path + "/reminders/" + reminderId + "/complete")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("COMPLETED"));
		mockMvc.perform(get(path + "/reminders/" + reminderId)
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("COMPLETED"))
				.andExpect(jsonPath("$.completedAt").isNotEmpty());
		mockMvc.perform(put(path + "/reminders/" + reminderId)
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"reminderType":"HEALTH_REVIEW","title":"Changed",
								 "details":null,"dueAt":"2030-01-01T00:00:00Z"}
								"""))
				.andExpect(status().isConflict());
	}

	@Test
	void authorizesSmartCareWritersAndRejectsCrossFarmAnimalAndEvidenceIds() throws Exception {
		Fixture fixture = createFixture();
		User admin = createUser();
		User staff = createUser();
		User viewer = createUser();
		farmMemberService.addMember(fixture.owner().getId(), fixture.farm().getId(), admin.getId(), "ADMIN");
		farmMemberService.addMember(fixture.owner().getId(), fixture.farm().getId(), staff.getId(), "STAFF");
		farmMemberService.addMember(fixture.owner().getId(), fixture.farm().getId(), viewer.getId(), "VIEWER");

		String profileJson = """
				{"healthStatus":"STABLE","healthNotes":"Recorded by a farm member",
				 "knownAllergies":null,"healthConsiderations":null,
				 "lastReviewedAt":null,"nextReviewAt":null}
				""";
		mockMvc.perform(put(healthPath(fixture) + "/profile")
						.header("Authorization", bearer(admin))
						.contentType(MediaType.APPLICATION_JSON)
						.content(profileJson))
				.andExpect(status().isOk());
		mockMvc.perform(put(healthPath(fixture) + "/profile")
						.header("Authorization", bearer(staff))
						.contentType(MediaType.APPLICATION_JSON)
						.content(profileJson))
				.andExpect(status().isOk());
		mockMvc.perform(put(healthPath(fixture) + "/profile")
						.header("Authorization", bearer(viewer))
						.contentType(MediaType.APPLICATION_JSON)
						.content(profileJson))
				.andExpect(status().isForbidden());
		mockMvc.perform(get(healthPath(fixture) + "/profile"))
				.andExpect(status().isUnauthorized());

		Farm otherFarm = farmService.createFarm(
				fixture.owner().getId(), "Other farm " + UUID.randomUUID());
		Animal otherAnimal = animalService.createAnimal(
				fixture.owner().getId(),
				otherFarm.getId(),
				"Other animal",
				"CATTLE",
				"tag-" + UUID.randomUUID());
		String otherPath = healthPath(otherFarm.getId(), otherAnimal.getId());
		MvcResult recordResult = mockMvc.perform(post(otherPath + "/records")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"title":"Other farm note","summary":null,
								 "occurredAt":"2026-01-01T12:00:00Z"}
								"""))
				.andExpect(status().isCreated())
				.andReturn();
		Long otherRecordId = numberProperty(
				recordResult.getResponse().getContentAsString(), "recordId");
		HerdGuardianEvidence evidence = createHerdGuardianEvidence(fixture);

		mockMvc.perform(get(healthPath(otherFarm.getId(), fixture.animal().getId()) + "/records")
						.header("Authorization", fixture.token()))
				.andExpect(status().isNotFound());
		mockMvc.perform(post(otherPath + "/records/" + otherRecordId + "/herd-guardian-links")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"alertId":%d,"detectionId":null}
								""".formatted(evidence.alert().getAlertId())))
				.andExpect(status().isNotFound());
		mockMvc.perform(post(otherPath + "/records/" + otherRecordId + "/herd-guardian-links")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"alertId":null,"detectionId":%d}
								""".formatted(evidence.detection().getDetectionId())))
				.andExpect(status().isNotFound());
		assertThat(jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM health_record_alert_links WHERE health_record_id = ?",
				Long.class,
				otherRecordId)).isZero();
	}

	@Test
	void rejectsInvalidDatesAndLinksHerdGuardianEvidenceWithoutChangingIt() throws Exception {
		Fixture fixture = createFixture();
		String path = healthPath(fixture);
		mockMvc.perform(post(path + "/vaccinations")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"vaccinationName":"Invalid","administeredOn":"2026-01-10",
								 "nextDueOn":"2026-01-09"}
								"""))
				.andExpect(status().isBadRequest());

		MvcResult recordResult = mockMvc.perform(post(path + "/records")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"title":"Review note","summary":"Existing observation",
								 "occurredAt":"2026-01-01T00:00:00Z"}
								"""))
				.andExpect(status().isCreated())
				.andReturn();
		Long recordId = numberProperty(recordResult.getResponse().getContentAsString(), "recordId");

		HerdGuardianEvidence evidence = createHerdGuardianEvidence(fixture);
		HerdGuardianDetection detection = evidence.detection();
		HerdGuardianAlert alert = evidence.alert();

		mockMvc.perform(post(path + "/records/" + recordId + "/herd-guardian-links")
						.header("Authorization", fixture.token())
						.contentType(MediaType.APPLICATION_JSON)
						.content("""
								{"alertId":%d,"detectionId":%d}
								""".formatted(alert.getAlertId(), detection.getDetectionId())))
				.andExpect(status().isCreated())
				.andExpect(jsonPath("$.alertId").value(alert.getAlertId()))
				.andExpect(jsonPath("$.detectionId").value(detection.getDetectionId()));
		mockMvc.perform(get(path + "/records/" + recordId + "/herd-guardian-links")
						.header("Authorization", fixture.token()))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$[0].alertId").value(alert.getAlertId()))
				.andExpect(jsonPath("$[0].detectionId").value(detection.getDetectionId()));
		assertThat(jdbcTemplate.queryForObject(
				"SELECT state FROM herd_guardian_alerts WHERE alert_id = ?",
				String.class,
				alert.getAlertId())).isEqualTo("ACTIVE");
		assertThat(jdbcTemplate.queryForObject(
				"SELECT alert_id FROM herd_guardian_detections WHERE detection_id = ?",
				Long.class,
				detection.getDetectionId())).isEqualTo(alert.getAlertId());
	}

	private Fixture createFixture() {
		User owner = createUser();
		Farm farm = farmService.createFarm(owner.getId(), "SmartCare farm " + UUID.randomUUID());
		Animal animal = animalService.createAnimal(
				owner.getId(), farm.getId(), "Animal " + UUID.randomUUID(), "CATTLE", "tag-" + UUID.randomUUID());
		Collar collar = collarService.createCollar(
				owner.getId(),
				farm.getId(),
				animal.getId(),
				"PHYSICAL",
				"smartcare-" + UUID.randomUUID(),
				"SmartCare collar");
		return new Fixture(owner, farm, animal, collar, bearer(owner));
	}

	private HerdGuardianEvidence createHerdGuardianEvidence(Fixture fixture) {
		Instant measuredAt = Instant.parse("2026-01-01T10:00:00Z");
		CollarAnimalAssignment assignment = assignmentRepository.saveAndFlush(new CollarAnimalAssignment(
				fixture.collar().getId(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				measuredAt.minusSeconds(600),
				null));
		TelemetryReading reading = readingRepository.saveAndFlush(new TelemetryReading(
				UUID.randomUUID().toString(),
				fixture.collar().getId(),
				fixture.farm().getId(),
				assignment.getAssignmentId(),
				"PHYSICAL",
				measuredAt,
				measuredAt.plusSeconds(2),
				null,
				null,
				"NO_FIX",
				new BigDecimal("45.00"),
				"WALKING",
				new BigDecimal("38.20"),
				new BigDecimal("80.00"),
				"NORMAL",
				"CONNECTED",
				(short) -80,
				"OK",
				(short) 1));
		HerdGuardianDetection detection = detectionRepository.saveAndFlush(new HerdGuardianDetection(
				reading.getReadingId(),
				reading.getEventUuid(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				fixture.collar().getId(),
				"TEMPERATURE_HIGH",
				"40.00",
				"C",
				new BigDecimal("38.20"),
				new BigDecimal("37.00"),
				new BigDecimal("39.00"),
				new BigDecimal("1.80"),
				"HIGH",
				"HIGH",
				12,
				measuredAt,
				false,
				"Recorded statistical anomaly"));
		HerdGuardianAlert alert = alertRepository.saveAndFlush(new HerdGuardianAlert(
				detection.getDetectionId(),
				detection.getCategory(),
				fixture.farm().getId(),
				fixture.animal().getId(),
				fixture.collar().getId()));
		detection.attachToAlert(alert.getAlertId());
		detectionRepository.saveAndFlush(detection);
		return new HerdGuardianEvidence(alert, detection);
	}

	private User createUser() {
		String suffix = UUID.randomUUID().toString();
		return userService.createUser(suffix + "@example.test", "test-password-hash", "SmartCare " + suffix);
	}

	private String bearer(User user) {
		return "Bearer " + jwtTokenService.issueAccessToken(user).value();
	}

	private String healthPath(Fixture fixture) {
		return healthPath(fixture.farm().getId(), fixture.animal().getId());
	}

	private String healthPath(Long farmId, Long animalId) {
		return HEALTH_PATH.formatted(farmId, animalId);
	}

	private Long numberProperty(String json, String property) {
		Matcher matcher = Pattern.compile("\"" + Pattern.quote(property) + "\":([0-9]+)").matcher(json);
		assertThat(matcher.find()).as("JSON property %s exists", property).isTrue();
		return Long.parseLong(matcher.group(1));
	}

	private record Fixture(User owner, Farm farm, Animal animal, Collar collar, String token) {
	}

	private record HerdGuardianEvidence(HerdGuardianAlert alert, HerdGuardianDetection detection) {
	}
}
