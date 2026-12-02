package za.co.smartcollar.api.herdguardian;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.ObjectMapper;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.HerdGuardianDetection;
import za.co.smartcollar.api.entity.HerdGuardianMlAssessment;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianDetectionRepository;
import za.co.smartcollar.api.repository.HerdGuardianMlAssessmentRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceGateway;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome.Status;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceResponse;
import za.co.smartcollar.api.herdguardian.ml.MlServiceProperties;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationService;

@Service
public class HerdGuardianProcessingService {

	private static final Logger LOGGER = LoggerFactory.getLogger(HerdGuardianProcessingService.class);
	private static final String ML_DETECTION_CATEGORY = "ML_ANOMALY";
	private static final BigDecimal TEMPERATURE_FLOOR = new BigDecimal("0.5");
	private static final BigDecimal ACTIVITY_FLOOR = BigDecimal.TEN;
	private static final BigDecimal GPS_FLOOR_METERS = BigDecimal.valueOf(100);
	private static final BigDecimal HIGH_SEVERITY_MULTIPLIER = BigDecimal.valueOf(2);
	private static final BigDecimal RARE_MOVEMENT_PERCENT = BigDecimal.valueOf(5);
	private static final Set<String> ACTIVE_ALERT_STATES = Set.of("ACTIVE", "ACKNOWLEDGED");
	private static final Set<String> MOVEMENT_STATES = Set.of("RESTING", "WALKING", "ACTIVE");

	private final TelemetryReadingRepository readingRepository;
	private final CollarAnimalAssignmentRepository assignmentRepository;
	private final AnimalRepository animalRepository;
	private final HerdGuardianDetectionRepository detectionRepository;
	private final HerdGuardianAlertRepository alertRepository;
	private final AnimalBaselineService baselineService;
	private final HerdGuardianProperties properties;
	private final SmartResponseNotificationService smartResponseNotificationService;
	private final MlInferenceGateway mlInferenceGateway;
	private final HerdGuardianMlAssessmentRepository mlAssessmentRepository;
	private final MlServiceProperties mlServiceProperties;
	private final ObjectMapper objectMapper;

	public HerdGuardianProcessingService(
			TelemetryReadingRepository readingRepository,
			CollarAnimalAssignmentRepository assignmentRepository,
			AnimalRepository animalRepository,
			HerdGuardianDetectionRepository detectionRepository,
			HerdGuardianAlertRepository alertRepository,
			AnimalBaselineService baselineService,
			HerdGuardianProperties properties,
			SmartResponseNotificationService smartResponseNotificationService,
			MlInferenceGateway mlInferenceGateway,
			HerdGuardianMlAssessmentRepository mlAssessmentRepository,
			MlServiceProperties mlServiceProperties,
			ObjectMapper objectMapper) {
		this.readingRepository = readingRepository;
		this.assignmentRepository = assignmentRepository;
		this.animalRepository = animalRepository;
		this.detectionRepository = detectionRepository;
		this.alertRepository = alertRepository;
		this.baselineService = baselineService;
		this.properties = properties;
		this.smartResponseNotificationService = smartResponseNotificationService;
		this.mlInferenceGateway = mlInferenceGateway;
		this.mlAssessmentRepository = mlAssessmentRepository;
		this.mlServiceProperties = mlServiceProperties;
		this.objectMapper = objectMapper;
	}

	@Transactional
	public void processReading(Long readingId) {
		TelemetryReading reading = readingRepository.findById(readingId)
				.orElseThrow(() -> new IllegalArgumentException("Telemetry reading was not found"));
		if (reading.getAssignmentId() == null) {
			return;
		}
		if (!"PHYSICAL".equals(reading.getDataOrigin())) {
			return;
		}

		List<CollarAnimalAssignment> assignments = assignmentRepository
				.findAllByAssignmentIdInAndCollarIdAndFarmId(
						List.of(reading.getAssignmentId()), reading.getCollarId(), reading.getFarmId());
		if (assignments.size() != 1) {
			throw new IllegalStateException("Telemetry reading has no unique historical animal assignment");
		}
		Long animalId = assignments.get(0).getAnimalId();
		Animal animal = animalRepository.findByIdAndFarmIdForUpdate(animalId, reading.getFarmId())
				.orElseThrow(() -> new IllegalStateException("Historical animal assignment is unavailable"));

		Instant detectedAt = Instant.now();
		List<TelemetryReading> priorReadings = baselineService.priorReadings(
				reading.getFarmId(), animal.getId(), reading.getMeasuredAt());
		boolean historical = isDelayed(reading.getMeasuredAt(), detectedAt);
		List<DetectionCandidate> candidates = detect(reading, priorReadings);

		for (DetectionCandidate candidate : candidates) {
			if (detectionRepository.existsByReadingIdAndCategory(readingId, candidate.category())) {
				continue;
			}
			String severity = historical
					? "INFORMATIONAL"
					: severity(candidate.deviationMagnitude(), candidate.rangeRadius());
			String explanation = explain(candidate, historical, reading.getMeasuredAt(), detectedAt);
			HerdGuardianDetection detection = detectionRepository.saveAndFlush(new HerdGuardianDetection(
					reading.getReadingId(),
					reading.getEventUuid(),
					reading.getFarmId(),
					animal.getId(),
					reading.getCollarId(),
					candidate.category(),
					candidate.observedValue(),
					candidate.unit(),
					candidate.expectedMedian(),
					candidate.expectedLowerBound(),
					candidate.expectedUpperBound(),
					candidate.deviationMagnitude(),
					severity,
					confidence(candidate.supportingSampleCount()),
					candidate.supportingSampleCount(),
					reading.getMeasuredAt(),
					historical,
					explanation));
			if (!historical) {
				HerdGuardianAlert alert = alertRepository.findActiveAlertForUpdate(
								reading.getFarmId(),
								animal.getId(),
								candidate.category(),
								ACTIVE_ALERT_STATES)
						.orElseGet(() -> alertRepository.saveAndFlush(new HerdGuardianAlert(
								detection.getDetectionId(),
								candidate.category(),
								reading.getFarmId(),
								animal.getId(),
								reading.getCollarId())));
				detection.attachToAlert(alert.getAlertId());
				detectionRepository.saveAndFlush(detection);
				smartResponseNotificationService.enqueueForAlert(alert, detection);
			}
		}

		processMlAssessment(reading, animal.getId(), priorReadings, historical, detectedAt);
		baselineService.refreshForAnimal(reading.getFarmId(), animal.getId(), detectedAt);
	}

	private void processMlAssessment(
			TelemetryReading reading,
			Long animalId,
			List<TelemetryReading> priorReadings,
			boolean historical,
			Instant assessedAt) {
		if (!mlServiceProperties.isEnabled()
				|| mlAssessmentRepository.existsByReadingId(reading.getReadingId())) {
			return;
		}

		MlInferenceOutcome outcome;
		if (!hasBehavioralObservation(reading)) {
			outcome = MlInferenceOutcome.unavailable(Status.INSUFFICIENT_HISTORY, "NO_BEHAVIORAL_FEATURES");
		} else if (!hasSufficientHistory(priorReadings)) {
			outcome = MlInferenceOutcome.unavailable(Status.INSUFFICIENT_HISTORY, "INSUFFICIENT_ANIMAL_HISTORY");
		} else {
			outcome = mlInferenceGateway.infer(reading, animalId);
		}

		String featureDeviationsJson = serializeFeatureDeviations(outcome.response());
		HerdGuardianMlAssessment assessment = mlAssessmentRepository.saveAndFlush(
				new HerdGuardianMlAssessment(
						reading, animalId, outcome, featureDeviationsJson, assessedAt));
		LOGGER.info(
				"ML assessment completed with status {}",
				outcome.status().name());

		MlInferenceResponse response = outcome.response();
		if (response == null || !"ANOMALOUS_PATTERN".equals(response.riskCategory())) {
			return;
		}
		if (detectionRepository.existsByReadingIdAndCategory(reading.getReadingId(), ML_DETECTION_CATEGORY)) {
			return;
		}

		HerdGuardianDetection detection = detectionRepository.saveAndFlush(new HerdGuardianDetection(
				reading.getReadingId(),
				reading.getEventUuid(),
				reading.getFarmId(),
				animalId,
				reading.getCollarId(),
				ML_DETECTION_CATEGORY,
				response.anomalyScore().stripTrailingZeros().toPlainString(),
				"anomaly score",
				null,
				null,
				null,
				null,
				"INFORMATIONAL",
				"LOW",
				priorReadings.size(),
				reading.getMeasuredAt(),
				historical,
				response.explanation(),
				assessment.getAssessmentId()));
		if (historical) {
			return;
		}

		HerdGuardianAlert alert = alertRepository.findActiveAlertForUpdate(
						reading.getFarmId(),
						animalId,
						ML_DETECTION_CATEGORY,
						ACTIVE_ALERT_STATES)
				.orElseGet(() -> alertRepository.saveAndFlush(new HerdGuardianAlert(
						detection.getDetectionId(),
						ML_DETECTION_CATEGORY,
						reading.getFarmId(),
						animalId,
						reading.getCollarId())));
		detection.attachToAlert(alert.getAlertId());
		detectionRepository.saveAndFlush(detection);
		smartResponseNotificationService.enqueueForAlert(alert, detection);
	}

	private boolean hasSufficientHistory(List<TelemetryReading> readings) {
		List<TelemetryReading> usable = readings.stream()
				.filter(this::hasBehavioralObservation)
				.toList();
		if (usable.size() < mlServiceProperties.getMinimumHistorySamples()) {
			return false;
		}
		long distinctDays = usable.stream()
				.map(reading -> reading.getMeasuredAt().atZone(ZoneOffset.UTC).toLocalDate())
				.distinct()
				.count();
		return distinctDays >= mlServiceProperties.getMinimumHistoryDays();
	}

	private boolean hasBehavioralObservation(TelemetryReading reading) {
		return reading.getActivityPercent() != null
				|| reading.getTemperatureC() != null
				|| hasGpsFix(reading)
				|| (reading.getMovementState() != null
						&& MOVEMENT_STATES.contains(reading.getMovementState()));
	}

	private String serializeFeatureDeviations(MlInferenceResponse response) {
		if (response == null) {
			return null;
		}
		try {
			return objectMapper.writeValueAsString(response.featureDeviations());
		} catch (JacksonException error) {
			throw new IllegalStateException("Validated ML evidence could not be persisted", error);
		}
	}

	private List<DetectionCandidate> detect(
			TelemetryReading observed, List<TelemetryReading> history) {
		List<DetectionCandidate> candidates = new ArrayList<>();
		addNumericCandidate(
				candidates, observed, history,
				"TEMPERATURE_DEVIATION", "°C",
				TelemetryReading::getTemperatureC, TEMPERATURE_FLOOR);
		addNumericCandidate(
				candidates, observed, history,
				"ACTIVITY_DEVIATION", "%", TelemetryReading::getActivityPercent, ACTIVITY_FLOOR);
		addGpsCandidate(candidates, observed, history);
		addMovementCandidate(candidates, observed, history);
		return candidates;
	}

	private void addNumericCandidate(
			List<DetectionCandidate> candidates,
			TelemetryReading observed,
			List<TelemetryReading> history,
			String category,
			String unit,
			Function<TelemetryReading, BigDecimal> valueFunction,
			BigDecimal floor) {
		BigDecimal value = valueFunction.apply(observed);
		if (value == null) {
			return;
		}
		List<TelemetryReading> sameHour = history.stream()
				.filter(reading -> reading.getMeasuredAt().atZone(ZoneOffset.UTC).getHour()
						== observed.getMeasuredAt().atZone(ZoneOffset.UTC).getHour())
				.filter(reading -> valueFunction.apply(reading) != null)
				.toList();
		List<TelemetryReading> usable = sameHour.size() >= properties.getMinimumSamples()
				? sameHour
				: history.stream().filter(reading -> valueFunction.apply(reading) != null).toList();
		if (usable.size() < properties.getMinimumSamples()) {
			return;
		}
		List<BigDecimal> values = usable.stream().map(valueFunction).toList();
		BigDecimal median = HerdGuardianStatistics.median(values);
		BigDecimal[] bounds = HerdGuardianStatistics.expectedRange(values, median, floor);
		BigDecimal radius = bounds[1].subtract(bounds[0]).divide(BigDecimal.valueOf(2), 8, RoundingMode.HALF_UP);
		BigDecimal deviation = value.subtract(median).abs();
		if (value.compareTo(bounds[0]) >= 0 && value.compareTo(bounds[1]) <= 0) {
			return;
		}
		candidates.add(new DetectionCandidate(
				category.trim(),
				value.stripTrailingZeros().toPlainString(),
				unit,
				median,
				bounds[0],
				bounds[1],
				deviation,
				radius,
				usable.size()));
	}

	private void addGpsCandidate(
			List<DetectionCandidate> candidates,
			TelemetryReading observed,
			List<TelemetryReading> history) {
		if (!hasGpsFix(observed)) {
			return;
		}
		List<TelemetryReading> fixes = history.stream().filter(this::hasGpsFix).toList();
		if (fixes.size() < properties.getMinimumSamples()) {
			return;
		}
		BigDecimal centerLatitude = HerdGuardianStatistics.medianDoubles(
				fixes.stream().map(reading -> reading.getGpsLatitude().doubleValue()).toList());
		BigDecimal centerLongitude = HerdGuardianStatistics.medianDoubles(
				fixes.stream().map(reading -> reading.getGpsLongitude().doubleValue()).toList());
		List<BigDecimal> distances = fixes.stream()
				.map(reading -> distanceFrom(reading, centerLatitude, centerLongitude))
				.toList();
		BigDecimal median = HerdGuardianStatistics.median(distances);
		BigDecimal[] bounds = HerdGuardianStatistics.expectedRange(
				distances, median, GPS_FLOOR_METERS);
		BigDecimal upperBound = bounds[1];
		BigDecimal observedDistance = distanceFrom(observed, centerLatitude, centerLongitude);
		if (observedDistance.compareTo(upperBound) <= 0) {
			return;
		}
		BigDecimal radius = upperBound.subtract(median);
		candidates.add(new DetectionCandidate(
				"GPS_DISPLACEMENT_DEVIATION",
				observedDistance.stripTrailingZeros().toPlainString(),
				"m",
				median,
				bounds[0].max(BigDecimal.ZERO),
				upperBound,
				observedDistance.subtract(median),
				radius,
				fixes.size()));
	}

	private void addMovementCandidate(
			List<DetectionCandidate> candidates,
			TelemetryReading observed,
			List<TelemetryReading> history) {
		String state = observed.getMovementState();
		if (state == null || !MOVEMENT_STATES.contains(state)) {
			return;
		}
		Map<String, Long> counts = history.stream()
				.map(TelemetryReading::getMovementState)
				.filter(value -> value != null && MOVEMENT_STATES.contains(value))
				.collect(Collectors.groupingBy(Function.identity(), Collectors.counting()));
		long total = counts.values().stream().mapToLong(Long::longValue).sum();
		if (total < properties.getMinimumSamples()) {
			return;
		}
		long occurrences = counts.getOrDefault(state, 0L);
		BigDecimal frequency = BigDecimal.valueOf(occurrences)
				.multiply(BigDecimal.valueOf(100))
				.divide(BigDecimal.valueOf(total), 4, RoundingMode.HALF_UP);
		if (occurrences > 0 && frequency.compareTo(RARE_MOVEMENT_PERCENT) >= 0) {
			return;
		}
		candidates.add(new DetectionCandidate(
				"MOVEMENT_STATE_DEVIATION",
				state,
				"state",
				null,
				null,
				null,
				null,
				null,
				(int) total,
				Math.toIntExact(occurrences)));
	}

	private boolean hasGpsFix(TelemetryReading reading) {
		return reading.getGpsLatitude() != null
				&& reading.getGpsLongitude() != null
				&& reading.getGpsLatitude().compareTo(BigDecimal.valueOf(-90)) >= 0
				&& reading.getGpsLatitude().compareTo(BigDecimal.valueOf(90)) <= 0
				&& reading.getGpsLongitude().compareTo(BigDecimal.valueOf(-180)) >= 0
				&& reading.getGpsLongitude().compareTo(BigDecimal.valueOf(180)) <= 0
				&& ("FIX_2D".equals(reading.getGpsFixStatus())
						|| "FIX_3D".equals(reading.getGpsFixStatus()));
	}

	private BigDecimal distanceFrom(
			TelemetryReading reading, BigDecimal centerLatitude, BigDecimal centerLongitude) {
		return HerdGuardianStatistics.distanceMeters(
				reading.getGpsLatitude().doubleValue(),
				reading.getGpsLongitude().doubleValue(),
				centerLatitude.doubleValue(),
				centerLongitude.doubleValue());
	}

	private boolean isDelayed(Instant measuredAt, Instant detectedAt) {
		Duration delay = Duration.between(measuredAt, detectedAt);
		return delay.compareTo(properties.getAlertFreshnessWindow()) > 0;
	}

	private String severity(BigDecimal deviation, BigDecimal radius) {
		if (deviation != null && radius != null
				&& deviation.compareTo(radius.multiply(HIGH_SEVERITY_MULTIPLIER)) > 0) {
			return "HIGH";
		}
		return "MODERATE";
	}

	private String confidence(int samples) {
		String confidence = HerdGuardianStatistics.confidence(samples, properties.getMinimumSamples());
		if (confidence.equals("INSUFFICIENT_DATA")) {
			throw new IllegalStateException("Anomaly candidates require sufficient supporting samples");
		}
		return confidence;
	}

	private String explain(
			DetectionCandidate candidate,
			boolean historical,
			Instant measuredAt,
			Instant detectedAt) {
		String explanation;
		if (candidate.category().equals("MOVEMENT_STATE_DEVIATION")) {
			explanation = String.format(
					Locale.ROOT,
					"Movement state %s occurred %d times in %d prior assigned readings; states below %.0f%% are flagged.",
					candidate.observedValue(),
					candidate.movementOccurrences(),
					candidate.supportingSampleCount(),
					RARE_MOVEMENT_PERCENT.doubleValue())
					+ " Confidence is a sample-count tier, not a probability. This is a behavioural deviation, not a veterinary diagnosis.";
		} else {
			explanation = String.format(
					Locale.ROOT,
					"Observed %s %s is outside the individual expected range [%s, %s] %s (median %s; %d prior assigned readings). Confidence is a sample-count tier, not a probability. This is a behavioural deviation, not a veterinary diagnosis.",
					candidate.category().replace("_DEVIATION", "").toLowerCase(Locale.ROOT),
					candidate.observedValue(),
					format(candidate.expectedLowerBound()),
					format(candidate.expectedUpperBound()),
					candidate.unit(),
					format(candidate.expectedMedian()),
					candidate.supportingSampleCount());
		}
		if (historical) {
			Duration delay = Duration.between(measuredAt, detectedAt);
			explanation += String.format(
					Locale.ROOT,
					" Received after %d minutes; retained as historical evidence and not raised as a current alert.",
					delay.toMinutes());
		}
		return explanation;
	}

	private String format(BigDecimal value) {
		return value == null ? "not available" : value.stripTrailingZeros().toPlainString();
	}

	private record DetectionCandidate(
			String category,
			String observedValue,
			String unit,
			BigDecimal expectedMedian,
			BigDecimal expectedLowerBound,
			BigDecimal expectedUpperBound,
			BigDecimal deviationMagnitude,
			BigDecimal rangeRadius,
			int supportingSampleCount,
			int movementOccurrences) {

		DetectionCandidate(
				String category,
				String observedValue,
				String unit,
				BigDecimal expectedMedian,
				BigDecimal expectedLowerBound,
				BigDecimal expectedUpperBound,
				BigDecimal deviationMagnitude,
				BigDecimal rangeRadius,
				int supportingSampleCount) {
			this(category, observedValue, unit, expectedMedian, expectedLowerBound,
					expectedUpperBound, deviationMagnitude, rangeRadius, supportingSampleCount, 0);
		}
	}
}
