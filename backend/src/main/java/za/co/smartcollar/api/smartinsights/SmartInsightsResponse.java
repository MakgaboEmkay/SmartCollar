package za.co.smartcollar.api.smartinsights;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

public record SmartInsightsResponse(
		Long farmId,
		String farmName,
		LocalDate from,
		LocalDate to,
		LocalDate comparisonFrom,
		LocalDate comparisonTo,
		String requestedDataOrigin,
		Instant generatedAt,
		long totalAnimals,
		List<SpeciesCount> animalDistribution,
		List<CollarCoverage> collarCoverage,
		List<TelemetrySummary> telemetry,
		List<TelemetryTrendPoint> telemetryTrend,
		List<DetectionSummary> detections,
		List<AlertSummary> alerts,
		List<MlAssessmentSummary> mlAssessments,
		List<MlScorePoint> mlScoreTrend,
		SmartCareSummary smartCare,
		List<NotificationSummary> smartResponse,
		List<IncidentSummary> smartResponseIncidents,
		List<PeriodComparison> comparison,
		List<String> limitations) {

	public record SpeciesCount(String species, long animalCount) {
	}

	public record CollarCoverage(
			String dataOrigin,
			long totalCollars,
			long activeCollars,
			long assignedCollars,
			long freshCollars,
			long collarsWithoutReadings,
			long lowOrCriticalBatteryCollars,
			BigDecimal averageLatestBatteryPercent) {
	}

	public record TelemetrySummary(
			String dataOrigin,
			long readingCount,
			long animalsWithReadings,
			long animalsWithoutReadings,
			long activityValueCount,
			BigDecimal averageActivityPercent,
			long temperatureValueCount,
			BigDecimal averageTemperatureC,
			long batteryValueCount,
			BigDecimal averageBatteryPercent,
			Instant latestMeasuredAt,
			Instant latestReceivedAt) {
	}

	public record TelemetryTrendPoint(
			LocalDate date,
			String dataOrigin,
			long readingCount,
			long animalsWithReadings,
			long activityValueCount,
			BigDecimal averageActivityPercent,
			long temperatureValueCount,
			BigDecimal averageTemperatureC,
			long batteryValueCount,
			BigDecimal averageBatteryPercent) {
	}

	public record DetectionSummary(
			String dataOrigin, String severity, String category, long detectionCount) {
	}

	public record AlertSummary(
			String dataOrigin, String state, String severity, long alertCount) {
	}

	public record MlAssessmentSummary(
			String dataOrigin,
			String status,
			long assessmentCount,
			long scoredAssessmentCount,
			BigDecimal averageAnomalyScore) {
	}

	public record MlScorePoint(
			LocalDate date, String dataOrigin, long scoredAssessmentCount, BigDecimal averageAnomalyScore) {
	}

	public record SmartCareSummary(
			long healthProfileCount,
			List<ProfileStatusCount> profileStatuses,
			List<HealthRecordCount> healthRecords,
			long vaccinationRecordCount,
			long animalsWithVaccinationRecords,
			long overdueVaccinationsAsOfPeriodEnd,
			long vaccinationsDueWithin30DaysAfterPeriodEnd,
			long treatmentRecordCount,
			long activeTreatmentsAsOfPeriodEnd,
			long veterinaryVisitCount,
			long pendingReminders,
			long overdueRemindersAsOfPeriodEnd,
			long completedReminders,
			long cancelledReminders) {
	}

	public record ProfileStatusCount(String status, long animalCount) {
	}

	public record HealthRecordCount(String recordType, long recordCount) {
	}

	public record NotificationSummary(
			String dataOrigin, String channel, String status, long notificationCount) {
	}

	public record IncidentSummary(
			String dataOrigin, String state, String severity, long incidentCount) {
	}

	public record PeriodComparison(
			String dataOrigin,
			long currentTelemetryReadings,
			long previousTelemetryReadings,
			long currentDetections,
			long previousDetections,
			long currentAlerts,
			long previousAlerts,
			long currentMlAssessments,
			long previousMlAssessments) {
	}
}
