package za.co.smartcollar.api.smartinsights;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.repository.SmartInsightsRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.AlertSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.CollarCoverage;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.DetectionSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.HealthRecordCount;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.IncidentSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.MlAssessmentSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.MlScorePoint;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.NotificationSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.PeriodComparison;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.ProfileStatusCount;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.SmartCareSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.SpeciesCount;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.TelemetrySummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.TelemetryTrendPoint;

@Service
public class SmartInsightsService {

	private static final int DEFAULT_PERIOD_DAYS = 30;
	private static final int MAX_PERIOD_DAYS = 366;
	private static final List<String> LIMITATIONS = List.of(
			"Telemetry, detections, alerts, ML assessments, and SmartResponse summaries remain grouped by PHYSICAL or SIMULATED origin; they are not silently combined.",
			"Farm inventory and SmartCare health records are user-entered records and are not sensor-origin measurements.",
			"Collar active/assigned status and battery indicators are a current inventory snapshot, not historical collar-state records.",
			"Animals without a reading means no selected-origin telemetry was recorded in the period; it does not prove that an animal or device was offline.",
			"Activity, temperature, and battery averages use only rows where each value was recorded; missing values are not imputed.",
			"Anomaly scores are model scores, not probabilities or veterinary diagnoses.",
			"SmartResponse incident counts are distinct Herd Guardian alerts with persisted SmartResponse notifications; the system has no separate incident entity.",
			"Health reminders are persisted records; this report does not imply that a notification was dispatched or delivered.");
	private static final List<String> DATA_ORIGINS = List.of("ALL", "PHYSICAL", "SIMULATED");

	private final FarmAuthorizationService authorizationService;
	private final SmartInsightsRepository insightsRepository;

	public SmartInsightsService(
			FarmAuthorizationService authorizationService,
			SmartInsightsRepository insightsRepository) {
		this.authorizationService = authorizationService;
		this.insightsRepository = insightsRepository;
	}

	@Transactional(readOnly = true)
	public SmartInsightsResponse overview(
			Long userId, Long farmId, LocalDate requestedFrom, LocalDate requestedTo, String requestedOrigin) {
		Farm farm = authorizationService.requireAccess(userId, farmId);
		String dataOrigin = normalizeOrigin(requestedOrigin);
		LocalDate today = LocalDate.now(ZoneOffset.UTC);
		LocalDate to = requestedTo == null ? today : requestedTo;
		LocalDate from = requestedFrom == null ? to.minusDays(DEFAULT_PERIOD_DAYS - 1L) : requestedFrom;
		validatePeriod(from, to, today);

		Instant fromTime = from.atStartOfDay(ZoneOffset.UTC).toInstant();
		Instant toExclusive = to.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant();
		List<SpeciesCount> animalDistribution = insightsRepository.animalDistribution(farmId);
		long totalAnimals = animalDistribution.stream()
				.mapToLong(SpeciesCount::animalCount)
				.sum();

		LocalDate previousTo = from.minusDays(1);
		long periodLength = ChronoUnit.DAYS.between(from, to) + 1;
		LocalDate previousFrom = from.minusDays(periodLength);
		Instant previousFromTime = previousFrom.atStartOfDay(ZoneOffset.UTC).toInstant();
		Instant previousToExclusive = from.atStartOfDay(ZoneOffset.UTC).toInstant();

		List<CollarCoverage> collarCoverage = insightsRepository.collarCoverage(
				farmId, Instant.now().minus(24, ChronoUnit.HOURS), dataOrigin);
		List<TelemetrySummary> telemetry = insightsRepository.telemetrySummary(
				farmId, fromTime, toExclusive, dataOrigin, totalAnimals);
		List<TelemetryTrendPoint> telemetryTrend = insightsRepository.telemetryTrend(
				farmId, fromTime, toExclusive, dataOrigin);
		List<DetectionSummary> detections = insightsRepository.detectionSummary(
				farmId, fromTime, toExclusive, dataOrigin);
		List<AlertSummary> alerts = insightsRepository.alertSummary(
				farmId, fromTime, toExclusive, dataOrigin);
		List<MlAssessmentSummary> mlAssessments = insightsRepository.mlAssessmentSummary(
				farmId, fromTime, toExclusive, dataOrigin);
		List<MlScorePoint> mlScoreTrend = insightsRepository.mlScoreTrend(
				farmId, fromTime, toExclusive, dataOrigin);
		List<NotificationSummary> smartResponse = insightsRepository.notificationSummary(
				farmId, fromTime, toExclusive, dataOrigin);
		List<IncidentSummary> smartResponseIncidents = insightsRepository.smartResponseIncidentSummary(
				farmId, fromTime, toExclusive, dataOrigin);
		SmartCareSummary smartCare = smartCareSummary(farmId, from, to, toExclusive);
		List<PeriodComparison> comparison = comparison(
				farmId,
				previousFromTime,
				previousToExclusive,
				dataOrigin,
				telemetry,
				detections,
				alerts,
				mlAssessments);

		return new SmartInsightsResponse(
				farm.getId(),
				farm.getName(),
				from,
				to,
				previousFrom,
				previousTo,
				dataOrigin,
				Instant.now(),
				totalAnimals,
				animalDistribution,
				collarCoverage,
				telemetry,
				telemetryTrend,
				detections,
				alerts,
				mlAssessments,
				mlScoreTrend,
				smartCare,
				smartResponse,
				smartResponseIncidents,
				comparison,
				LIMITATIONS);
	}

	private SmartCareSummary smartCareSummary(
			Long farmId, LocalDate from, LocalDate to, Instant toExclusive) {
		long[] vaccinations = insightsRepository.vaccinationSummary(farmId, to, to.plusDays(30));
		long[] treatments = insightsRepository.treatmentSummary(farmId, from, to);
		long[] reminders = insightsRepository.reminderSummary(farmId, toExclusive);
		List<ProfileStatusCount> profileStatuses = insightsRepository.profileStatuses(farmId);
		List<HealthRecordCount> healthRecords = insightsRepository.healthRecordCounts(
				farmId,
				from.atStartOfDay(ZoneOffset.UTC).toInstant(),
				toExclusive);
		return new SmartCareSummary(
				insightsRepository.healthProfileCount(farmId),
				profileStatuses,
				healthRecords,
				vaccinations[0],
				vaccinations[1],
				vaccinations[2],
				vaccinations[3],
				treatments[0],
				treatments[1],
				insightsRepository.veterinaryVisitCount(farmId, from, to.plusDays(1)),
				reminders[0],
				reminders[1],
				reminders[2],
				reminders[3]);
	}

	private List<PeriodComparison> comparison(
			Long farmId,
			Instant previousFrom,
			Instant previousToExclusive,
			String origin,
			List<TelemetrySummary> telemetry,
			List<DetectionSummary> detections,
			List<AlertSummary> alerts,
			List<MlAssessmentSummary> assessments) {
		Map<String, Long> previousTelemetry = insightsRepository.telemetryCounts(
				farmId, previousFrom, previousToExclusive, origin);
		Map<String, Long> previousDetections = insightsRepository.detectionCounts(
				farmId, previousFrom, previousToExclusive, origin);
		Map<String, Long> previousAlerts = insightsRepository.alertCounts(
				farmId, previousFrom, previousToExclusive, origin);
		Map<String, Long> previousAssessments = insightsRepository.mlAssessmentCounts(
				farmId, previousFrom, previousToExclusive, origin);

		List<String> origins = origin.equals("ALL")
				? List.of("PHYSICAL", "SIMULATED")
				: List.of(origin);
		Map<String, Long> currentTelemetry = telemetry.stream().collect(java.util.stream.Collectors.toMap(
				TelemetrySummary::dataOrigin, TelemetrySummary::readingCount));
		Map<String, Long> currentDetections = detections.stream().collect(java.util.stream.Collectors.groupingBy(
				DetectionSummary::dataOrigin,
				java.util.stream.Collectors.summingLong(DetectionSummary::detectionCount)));
		Map<String, Long> currentAlerts = alerts.stream().collect(java.util.stream.Collectors.groupingBy(
				AlertSummary::dataOrigin,
				java.util.stream.Collectors.summingLong(AlertSummary::alertCount)));
		Map<String, Long> currentAssessments = assessments.stream().collect(java.util.stream.Collectors.groupingBy(
				MlAssessmentSummary::dataOrigin,
				java.util.stream.Collectors.summingLong(MlAssessmentSummary::assessmentCount)));

		List<PeriodComparison> result = new ArrayList<>();
		for (String source : origins) {
			result.add(new PeriodComparison(
					source,
					currentTelemetry.getOrDefault(source, 0L),
					previousTelemetry.getOrDefault(source, 0L),
					currentDetections.getOrDefault(source, 0L),
					previousDetections.getOrDefault(source, 0L),
					currentAlerts.getOrDefault(source, 0L),
					previousAlerts.getOrDefault(source, 0L),
					currentAssessments.getOrDefault(source, 0L),
					previousAssessments.getOrDefault(source, 0L)));
		}
		return List.copyOf(result);
	}

	private String normalizeOrigin(String origin) {
		String normalized = origin == null ? "ALL" : origin.trim().toUpperCase();
		if (!DATA_ORIGINS.contains(normalized)) {
			throw new IllegalArgumentException("dataOrigin must be ALL, PHYSICAL, or SIMULATED");
		}
		return normalized;
	}

	private void validatePeriod(LocalDate from, LocalDate to, LocalDate today) {
		if (from.isAfter(to)) {
			throw new IllegalArgumentException("from must not be after to");
		}
		if (to.isAfter(today)) {
			throw new IllegalArgumentException("to must not be in the future");
		}
		long days = ChronoUnit.DAYS.between(from, to) + 1;
		if (days > MAX_PERIOD_DAYS) {
			throw new IllegalArgumentException("The reporting period must not exceed 366 days");
		}
	}
}
