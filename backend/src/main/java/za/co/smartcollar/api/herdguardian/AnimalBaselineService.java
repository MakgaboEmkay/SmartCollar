package za.co.smartcollar.api.herdguardian;

import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.AnimalBaseline;
import za.co.smartcollar.api.entity.AnimalBaselineMetric;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.herdguardian.dto.AnimalBaselineMetricResponse;
import za.co.smartcollar.api.herdguardian.dto.AnimalBaselineResponse;
import za.co.smartcollar.api.repository.AnimalBaselineMetricRepository;
import za.co.smartcollar.api.repository.AnimalBaselineRepository;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class AnimalBaselineService {

	static final String ALGORITHM_VERSION = "robust-median-mad-v1";
	static final short ALL_DAY_HOUR = 24;
	static final String TEMPERATURE = "TEMPERATURE_C";
	static final String ACTIVITY = "ACTIVITY_PERCENT";
	static final String GPS_DISPLACEMENT = "GPS_DISPLACEMENT_M";
	static final String MOVEMENT_STATE = "MOVEMENT_STATE";

	private static final BigDecimal TEMPERATURE_FLOOR = new BigDecimal("0.5");
	private static final BigDecimal ACTIVITY_FLOOR = BigDecimal.TEN;
	private static final BigDecimal GPS_FLOOR_METERS = BigDecimal.valueOf(100);
	private static final Set<String> MOVEMENT_STATES = Set.of("RESTING", "WALKING", "ACTIVE");

	private final FarmAuthorizationService authorizationService;
	private final AnimalRepository animalRepository;
	private final AnimalBaselineRepository baselineRepository;
	private final AnimalBaselineMetricRepository metricRepository;
	private final TelemetryReadingRepository readingRepository;
	private final HerdGuardianProperties properties;
	private final EntityManager entityManager;

	public AnimalBaselineService(
			FarmAuthorizationService authorizationService,
			AnimalRepository animalRepository,
			AnimalBaselineRepository baselineRepository,
			AnimalBaselineMetricRepository metricRepository,
			TelemetryReadingRepository readingRepository,
			HerdGuardianProperties properties,
			EntityManager entityManager) {
		this.authorizationService = authorizationService;
		this.animalRepository = animalRepository;
		this.baselineRepository = baselineRepository;
		this.metricRepository = metricRepository;
		this.readingRepository = readingRepository;
		this.properties = properties;
		this.entityManager = entityManager;
	}

	@Transactional
	public AnimalBaselineResponse getBaseline(Long userId, Long farmId, Long animalId) {
		authorizationService.requireAccess(userId, farmId);
		return refreshBaseline(farmId, animalId, Instant.now());
	}

	@Transactional
	public AnimalBaselineResponse refreshForAnimal(Long farmId, Long animalId, Instant asOf) {
		return refreshBaseline(farmId, animalId, asOf);
	}

	@Transactional
	public AnimalBaselineResponse refreshBaseline(Long farmId, Long animalId, Instant asOf) {
		Animal animal = animalRepository.findByIdAndFarmIdForUpdate(animalId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Animal not found in this farm"));
		Instant windowStart = asOf.minus(properties.getBaselineWindow());
		List<TelemetryReading> readings = loadRecentAssignedReadings(farmId, animalId, windowStart, asOf);
		Instant latestMeasurementAt = readings.stream()
				.map(TelemetryReading::getMeasuredAt)
				.max(Instant::compareTo)
				.orElse(null);

		AnimalBaseline baseline = baselineRepository.findByAnimalIdAndFarmIdForUpdate(animalId, farmId)
				.orElseGet(() -> baselineRepository.saveAndFlush(new AnimalBaseline(
						farmId, animal.getId(), ALGORITHM_VERSION, windowStart, asOf)));
		baseline.refresh(ALGORITHM_VERSION, windowStart, asOf, latestMeasurementAt);
		baselineRepository.saveAndFlush(baseline);
		metricRepository.deleteAllByBaselineId(baseline.getBaselineId());
		metricRepository.flush();

		List<AnimalBaselineMetric> metrics = calculateMetrics(baseline.getBaselineId(), readings);
		if (!metrics.isEmpty()) {
			metricRepository.saveAll(metrics);
			metricRepository.flush();
		}
		entityManager.refresh(baseline);
		return toResponse(baseline, metrics);
	}

	@Transactional(readOnly = true)
	public List<TelemetryReading> priorReadings(
			Long farmId, Long animalId, Instant measuredAt) {
		Instant start = measuredAt.minus(properties.getBaselineWindow());
		return loadRecentAssignedReadings(farmId, animalId, start, measuredAt);
	}

	int minimumSamples() {
		return properties.getMinimumSamples();
	}

	private List<TelemetryReading> loadRecentAssignedReadings(
			Long farmId, Long animalId, Instant from, Instant to) {
		List<TelemetryReading> readings = readingRepository.findAnimalHistory(
				farmId,
				animalId,
				from,
				to,
				PageRequest.of(
						0,
						properties.getMaximumSamples(),
						Sort.by(Sort.Order.desc("measuredAt"), Sort.Order.desc("readingId"))));
		readings = new ArrayList<>(readings);
		readings.sort((first, second) -> {
			int measuredAt = first.getMeasuredAt().compareTo(second.getMeasuredAt());
			return measuredAt != 0 ? measuredAt : first.getReadingId().compareTo(second.getReadingId());
		});
		return readings;
	}

	private List<AnimalBaselineMetric> calculateMetrics(
			Long baselineId, List<TelemetryReading> readings) {
		List<AnimalBaselineMetric> metrics = new ArrayList<>();
		addNumericMetric(metrics, baselineId, TEMPERATURE, readings,
				TelemetryReading::getTemperatureC, TEMPERATURE_FLOOR);
		addNumericMetric(metrics, baselineId, ACTIVITY, readings,
				TelemetryReading::getActivityPercent, ACTIVITY_FLOOR);
		addGpsMetric(metrics, baselineId, readings);
		addMovementMetrics(metrics, baselineId, readings);
		return metrics;
	}

	private void addNumericMetric(
			List<AnimalBaselineMetric> output,
			Long baselineId,
			String name,
			List<TelemetryReading> readings,
			java.util.function.Function<TelemetryReading, BigDecimal> valueFunction,
			BigDecimal floor) {
		Map<Short, List<BigDecimal>> byHour = new TreeMap<>();
		List<BigDecimal> all = new ArrayList<>();
		for (TelemetryReading reading : readings) {
			BigDecimal value = valueFunction.apply(reading);
			if (value == null) {
				continue;
			}
			all.add(value);
			short hour = (short) reading.getMeasuredAt().atZone(ZoneOffset.UTC).getHour();
			byHour.computeIfAbsent(hour, ignored -> new ArrayList<>()).add(value);
		}
		addNumericMetricRow(output, baselineId, name, ALL_DAY_HOUR, all, floor);
		byHour.forEach((hour, values) -> addNumericMetricRow(
				output, baselineId, name, hour, values, floor));
	}

	private void addNumericMetricRow(
			List<AnimalBaselineMetric> output,
			Long baselineId,
			String name,
			short hour,
			List<BigDecimal> values,
			BigDecimal floor) {
		if (values.isEmpty()) {
			return;
		}
		BigDecimal median = HerdGuardianStatistics.median(values);
		BigDecimal mad = HerdGuardianStatistics.medianAbsoluteDeviation(values, median);
		BigDecimal[] bounds = HerdGuardianStatistics.expectedRange(values, median, floor);
		output.add(new AnimalBaselineMetric(
				baselineId, name, hour, "", values.size(), 0, median, mad,
				bounds[0], bounds[1], null, null));
	}

	private void addGpsMetric(
			List<AnimalBaselineMetric> output, Long baselineId, List<TelemetryReading> readings) {
		List<TelemetryReading> fixes = readings.stream()
				.filter(this::hasGpsFix)
				.toList();
		if (fixes.isEmpty()) {
			return;
		}
		BigDecimal centerLatitude = HerdGuardianStatistics.medianDoubles(
				fixes.stream().map(reading -> reading.getGpsLatitude().doubleValue()).toList());
		BigDecimal centerLongitude = HerdGuardianStatistics.medianDoubles(
				fixes.stream().map(reading -> reading.getGpsLongitude().doubleValue()).toList());
		List<BigDecimal> distances = fixes.stream()
				.map(reading -> HerdGuardianStatistics.distanceMeters(
						reading.getGpsLatitude().doubleValue(),
						reading.getGpsLongitude().doubleValue(),
						centerLatitude.doubleValue(),
						centerLongitude.doubleValue()))
				.toList();
		BigDecimal median = HerdGuardianStatistics.median(distances);
		BigDecimal mad = HerdGuardianStatistics.medianAbsoluteDeviation(distances, median);
		BigDecimal[] bounds = HerdGuardianStatistics.expectedRange(
				distances, median, GPS_FLOOR_METERS);
		output.add(new AnimalBaselineMetric(
				baselineId,
				GPS_DISPLACEMENT,
				ALL_DAY_HOUR,
				"",
				fixes.size(),
				0,
				median,
				mad,
				bounds[0].max(BigDecimal.ZERO),
				bounds[1],
				centerLatitude.setScale(6, RoundingMode.HALF_UP),
				centerLongitude.setScale(6, RoundingMode.HALF_UP)));
	}

	private void addMovementMetrics(
			List<AnimalBaselineMetric> output, Long baselineId, List<TelemetryReading> readings) {
		Map<String, Integer> occurrences = new HashMap<>();
		for (TelemetryReading reading : readings) {
			String state = reading.getMovementState();
			if (state != null && MOVEMENT_STATES.contains(state)) {
				occurrences.merge(state, 1, Integer::sum);
			}
		}
		int total = occurrences.values().stream().mapToInt(Integer::intValue).sum();
		occurrences.forEach((state, count) -> output.add(new AnimalBaselineMetric(
				baselineId, MOVEMENT_STATE, ALL_DAY_HOUR, state, total, count,
				null, null, null, null, null, null)));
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

	private AnimalBaselineResponse toResponse(
			AnimalBaseline baseline, List<AnimalBaselineMetric> entities) {
		List<AnimalBaselineMetricResponse> metrics = entities.stream()
				.map(this::toMetricResponse)
				.toList();
		boolean temperatureReady = hasEnoughSamples(entities, TEMPERATURE);
		boolean activityReady = hasEnoughSamples(entities, ACTIVITY);
		boolean anyMetricReady = entities.stream()
				.anyMatch(metric -> metric.getSampleCount() >= properties.getMinimumSamples());
		String status = temperatureReady && activityReady
				? "READY"
				: anyMetricReady ? "PARTIAL" : "INSUFFICIENT_DATA";
		return new AnimalBaselineResponse(
				baseline.getFarmId(),
				baseline.getAnimalId(),
				baseline.getAlgorithmVersion(),
				status,
				baseline.getWindowStart(),
				baseline.getWindowEnd(),
				baseline.getLatestMeasurementAt(),
				baseline.getCreatedAt(),
				baseline.getUpdatedAt(),
				metrics);
	}

	private boolean hasEnoughSamples(List<AnimalBaselineMetric> metrics, String name) {
		return metrics.stream().anyMatch(metric ->
				metric.getMetricName().equals(name)
						&& metric.getHourOfDayUtc() == ALL_DAY_HOUR
						&& metric.getSampleCount() >= properties.getMinimumSamples());
	}

	private AnimalBaselineMetricResponse toMetricResponse(AnimalBaselineMetric metric) {
		int count = metric.getSampleCount();
		String confidence = HerdGuardianStatistics.confidence(count, properties.getMinimumSamples());
		String status = confidence.equals("INSUFFICIENT_DATA") ? "INSUFFICIENT_DATA" : "READY";
		String unit = switch (metric.getMetricName()) {
			case TEMPERATURE -> "°C";
			case ACTIVITY -> "%";
			case GPS_DISPLACEMENT -> "m";
			default -> "state";
		};
		return new AnimalBaselineMetricResponse(
				metric.getMetricName(),
				unit,
				metric.getHourOfDayUtc() == ALL_DAY_HOUR ? null : (int) metric.getHourOfDayUtc(),
				metric.getCategoryValue().isBlank() ? null : metric.getCategoryValue(),
				count,
				metric.getOccurrenceCount(),
				status,
				confidence,
				"SAMPLE_COUNT_ONLY",
				metric.getMedianValue(),
				metric.getMadValue(),
				metric.getLowerBound(),
				metric.getUpperBound(),
				metric.getCenterLatitude(),
				metric.getCenterLongitude());
	}
}
