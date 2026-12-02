package za.co.smartcollar.api.herdguardian;

import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.JacksonException;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.HerdGuardianAlertResponse;
import za.co.smartcollar.api.entity.HerdGuardianDetection;
import za.co.smartcollar.api.entity.HerdGuardianMlAssessment;
import za.co.smartcollar.api.herdguardian.dto.AnimalBaselineResponse;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponseItem;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianDetectionResponse;
import za.co.smartcollar.api.herdguardian.dto.HerdGuardianMlAssessmentResponse;
import za.co.smartcollar.api.herdguardian.ml.MlFeatureDeviation;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome.Status;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertResponseRepository;
import za.co.smartcollar.api.repository.HerdGuardianDetectionRepository;
import za.co.smartcollar.api.repository.HerdGuardianMlAssessmentRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class HerdGuardianReadService {

	private static final Set<String> ACTIVE_STATES = Set.of("ACTIVE", "ACKNOWLEDGED");

	private final FarmAuthorizationService authorizationService;
	private final AnimalRepository animalRepository;
	private final HerdGuardianDetectionRepository detectionRepository;
	private final HerdGuardianAlertRepository alertRepository;
	private final HerdGuardianAlertResponseRepository responseRepository;
	private final AnimalBaselineService baselineService;
	private final HerdGuardianMlAssessmentRepository mlAssessmentRepository;
	private final ObjectMapper objectMapper;

	public HerdGuardianReadService(
			FarmAuthorizationService authorizationService,
			AnimalRepository animalRepository,
			HerdGuardianDetectionRepository detectionRepository,
			HerdGuardianAlertRepository alertRepository,
			HerdGuardianAlertResponseRepository responseRepository,
			AnimalBaselineService baselineService,
			HerdGuardianMlAssessmentRepository mlAssessmentRepository,
			ObjectMapper objectMapper) {
		this.authorizationService = authorizationService;
		this.animalRepository = animalRepository;
		this.detectionRepository = detectionRepository;
		this.alertRepository = alertRepository;
		this.responseRepository = responseRepository;
		this.baselineService = baselineService;
		this.mlAssessmentRepository = mlAssessmentRepository;
		this.objectMapper = objectMapper;
	}

	@Transactional
	public AnimalBaselineResponse baseline(
			Long userId, Long farmId, Long animalId) {
		return baselineService.getBaseline(userId, farmId, animalId);
	}

	@Transactional(readOnly = true)
	public PageResponse<HerdGuardianDetectionResponse> detections(
			Long userId, Long farmId, Long animalId, int page, int size) {
		authorizationService.requireAccess(userId, farmId);
		Page<HerdGuardianDetection> detections;
		if (animalId == null) {
			detections = detectionRepository.findAllByFarmIdOrderByDetectedAtDescDetectionIdDesc(
					farmId, Pagination.byMemberId(page, size));
		} else {
			animalRepository.findByIdAndFarm_Id(animalId, farmId)
					.orElseThrow(() -> new ResourceNotFoundException("Animal not found in this farm"));
			detections = detectionRepository.findAllByFarmIdAndAnimalIdOrderByDetectedAtDescDetectionIdDesc(
					farmId, animalId, Pagination.byMemberId(page, size));
		}
		return PageResponse.from(detections, this::toDetectionResponse);
	}

	@Transactional(readOnly = true)
	public PageResponse<za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse> activeAlerts(
			Long userId, Long farmId, int page, int size) {
		authorizationService.requireAccess(userId, farmId);
		Page<HerdGuardianAlert> alerts = alertRepository
				.findAllByFarmIdAndStateInOrderByCreatedAtDescAlertIdDesc(
						farmId, ACTIVE_STATES, Pagination.byMemberId(page, size));
		return PageResponse.from(alerts, this::toAlertResponse);
	}

	@Transactional(readOnly = true)
	public PageResponse<za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse> incidents(
			Long userId, Long farmId, int page, int size) {
		authorizationService.requireAccess(userId, farmId);
		Page<HerdGuardianAlert> alerts = alertRepository
				.findAllByFarmIdOrderByCreatedAtDescAlertIdDesc(farmId, Pagination.byMemberId(page, size));
		return PageResponse.from(alerts, this::toAlertResponse);
	}

	@Transactional(readOnly = true)
	public PageResponse<HerdGuardianDetectionResponse> alertEvidence(
			Long userId, Long farmId, Long alertId, int page, int size) {
		authorizationService.requireAccess(userId, farmId);
		alertRepository.findByAlertIdAndFarmId(alertId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Alert not found in this farm"));
		Page<HerdGuardianDetection> detections =
				detectionRepository.findAllByAlertIdAndFarmIdOrderByMeasuredAtDescDetectionIdDesc(
						alertId, farmId, Pagination.byMemberId(page, size));
		return PageResponse.from(detections, this::toDetectionResponse);
	}

	@Transactional(readOnly = true)
	public HerdGuardianMlAssessmentResponse mlAssessment(Long userId, Long farmId, Long readingId) {
		authorizationService.requireAccess(userId, farmId);
		HerdGuardianMlAssessment assessment = mlAssessmentRepository
				.findByReadingIdAndFarmId(readingId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("ML assessment not found in this farm"));
		return toMlAssessmentResponse(assessment);
	}

	@Transactional(readOnly = true)
	public PageResponse<HerdGuardianMlAssessmentResponse> mlAssessmentHistory(
			Long userId,
			Long farmId,
			Long animalId,
			String status,
			String from,
			String to,
			int page,
			int size) {
		authorizationService.requireAccess(userId, farmId);
		if (animalId != null) {
			animalRepository.findByIdAndFarm_Id(animalId, farmId)
					.orElseThrow(() -> new ResourceNotFoundException("Animal not found in this farm"));
		}
		if (status != null) {
			try {
				Status.valueOf(status);
			} catch (IllegalArgumentException exception) {
				throw new IllegalArgumentException("status is not a supported ML assessment status");
			}
		}
		Instant fromTime = parseAssessmentTimestamp(from, "from");
		Instant toTime = parseAssessmentTimestamp(to, "to");
		if (fromTime != null && toTime != null && fromTime.isAfter(toTime)) {
			throw new IllegalArgumentException("from must not be after to");
		}

		Page<HerdGuardianMlAssessment> assessments = mlAssessmentRepository.findHistory(
				farmId,
				animalId,
				status,
				fromTime,
				toTime,
				Pagination.byMemberId(page, size));
		return PageResponse.from(assessments, this::toMlAssessmentResponse);
	}

	private Instant parseAssessmentTimestamp(String value, String parameterName) {
		if (value == null) {
			return null;
		}
		try {
			return Instant.parse(value);
		} catch (DateTimeParseException exception) {
			throw new IllegalArgumentException(parameterName + " must be an ISO-8601 timestamp");
		}
	}

	@Transactional(readOnly = true)
	public za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse alert(
			Long userId, Long farmId, Long alertId) {
		authorizationService.requireAccess(userId, farmId);
		HerdGuardianAlert alert = alertRepository.findByAlertIdAndFarmId(alertId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Alert not found in this farm"));
		return toAlertResponse(alert);
	}

	private za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse toAlertResponse(
			HerdGuardianAlert alert) {
		HerdGuardianDetection detection = detectionRepository
				.findByDetectionIdAndFarmId(alert.getDetectionId(), alert.getFarmId())
				.orElseThrow(() -> new IllegalStateException("Alert evidence is missing"));
		List<HerdGuardianAlertResponseItem> responses = responseRepository
				.findAllByAlertIdOrderByCreatedAtAscResponseIdAsc(alert.getAlertId())
				.stream()
				.map(HerdGuardianReadService::toResponseItem)
				.toList();
		return new za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse(
				alert.getAlertId(),
				alert.getFarmId(),
				alert.getAnimalId(),
				alert.getCollarId(),
				alert.getState(),
				alert.getCreatedAt(),
				alert.getAcknowledgedAt(),
				alert.getResolvedAt(),
				toDetectionResponse(detection),
				detectionRepository.countByAlertIdAndFarmId(alert.getAlertId(), alert.getFarmId()),
				responses);
	}

	private HerdGuardianDetectionResponse toDetectionResponse(HerdGuardianDetection detection) {
		HerdGuardianMlAssessmentResponse mlAssessment = detection.getMlAssessmentId() == null
				? null
				: mlAssessmentRepository.findById(detection.getMlAssessmentId())
						.map(this::toMlAssessmentResponse)
						.orElseThrow(() -> new IllegalStateException("ML detection evidence is missing"));
		return new HerdGuardianDetectionResponse(
				detection.getDetectionId(),
				detection.getReadingId(),
				detection.getEventUuid(),
				detection.getFarmId(),
				detection.getAnimalId(),
				detection.getCollarId(),
				detection.getCategory(),
				detection.getObservedValue(),
				detection.getUnit(),
				detection.getExpectedMedian(),
				detection.getExpectedLowerBound(),
				detection.getExpectedUpperBound(),
				detection.getDeviationMagnitude(),
				detection.getSeverity(),
				detection.getConfidence(),
				detection.getSupportingSampleCount(),
				detection.getMeasuredAt(),
				detection.getDetectedAt(),
				detection.isHistorical(),
				detection.getExplanation(),
				mlAssessment == null ? "RULE_BASED" : "MACHINE_LEARNING",
				mlAssessment);
	}

	private HerdGuardianMlAssessmentResponse toMlAssessmentResponse(HerdGuardianMlAssessment assessment) {
		List<MlFeatureDeviation> deviations = List.of();
		if (assessment.getFeatureDeviationsJson() != null) {
			try {
				deviations = objectMapper.readValue(
						assessment.getFeatureDeviationsJson(),
						new TypeReference<List<MlFeatureDeviation>>() {
						});
			} catch (JacksonException error) {
				throw new IllegalStateException("Persisted ML feature evidence is invalid", error);
			}
		}
		String explanation = assessment.getExplanation() == null
				? failureExplanation(assessment.getStatus())
				: assessment.getExplanation();
		return new HerdGuardianMlAssessmentResponse(
				assessment.getAssessmentId(),
				assessment.getReadingId(),
				assessment.getEventUuid(),
				assessment.getFarmId(),
				assessment.getAnimalId(),
				assessment.getCollarId(),
				assessment.getAssignmentId(),
				assessment.getStatus(),
				assessment.getFailureCode(),
				assessment.getModelVersion(),
				assessment.getAnomalyScore(),
				assessment.getRiskCategory(),
				deviations,
				explanation,
				assessment.getDataOrigin(),
				assessment.getTrainingDataOrigin(),
				assessment.getTrainingDatasetVersion(),
				assessment.getTrainingSampleCount(),
				assessment.getCalibratedProbability(),
				assessment.getModelTrainedAt(),
				assessment.getTrainingPeriodStart(),
				assessment.getTrainingPeriodEnd(),
				assessment.getMeasuredAt(),
				assessment.getReceivedAt(),
				assessment.getAssessedAt());
	}

	private String failureExplanation(String status) {
		return switch (status) {
			case "INSUFFICIENT_HISTORY" ->
				"ML assessment is not ready because this animal does not yet have sufficient eligible physical telemetry.";
			case "MODEL_NOT_READY" ->
				"No compatible promoted ML model is available. Existing statistical monitoring continues independently.";
			case "MODEL_STALE" ->
				"The ML model or its training data is stale and was not used for a detection.";
			case "SERVICE_UNAVAILABLE" ->
				"The ML service is unavailable. Existing statistical monitoring continues independently.";
			case "INVALID_RESPONSE" ->
				"The ML response failed validation and was discarded.";
			case "DISABLED" ->
				"ML integration is disabled. Existing statistical monitoring continues independently.";
			default -> "No ML assessment result is available.";
		};
	}

	private static HerdGuardianAlertResponseItem toResponseItem(HerdGuardianAlertResponse response) {
		return new HerdGuardianAlertResponseItem(
				response.getResponseId(),
				response.getUserId(),
				response.getAction(),
				response.getNote(),
				response.getCreatedAt());
	}
}
