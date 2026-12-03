package za.co.smartcollar.api.smartinsights;

import java.util.ArrayList;
import java.util.List;
import org.springframework.stereotype.Component;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.AlertSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.CollarCoverage;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.DetectionSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.HealthRecordCount;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.IncidentSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.MlAssessmentSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.MlScorePoint;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.NotificationSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.ProfileStatusCount;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.SpeciesCount;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.SmartCareSummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.TelemetrySummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.TelemetryTrendPoint;

@Component
public class SmartInsightsCsvWriter {

	private static final String HEADER =
			"farm_id,farm_name,period_from,period_to,section,source,date,metric,dimension,value,note";

	public String write(SmartInsightsResponse report) {
		List<String> rows = new ArrayList<>();
		rows.add(HEADER);
		String context = report.farmId() + "," + csv(report.farmName())
				+ "," + report.from() + "," + report.to();
		rows.add(context + ",REPORT,USER_RECORDED,,period,,selected reporting period,");
		rows.add(context + ",HERD,FARM_RECORDS,,animal_count,,," + report.totalAnimals() + ",");
		for (SpeciesCount item : report.animalDistribution()) {
			rows.add(context + ",HERD,FARM_RECORDS,,species_count," + csv(item.species()) + ","
					+ item.animalCount() + ",");
		}
		for (CollarCoverage item : report.collarCoverage()) {
			rows.add(context + ",COLLAR_COVERAGE," + csv(item.dataOrigin())
					+ ",,total_collars,," + item.totalCollars() + ",current inventory snapshot");
			rows.add(context + ",COLLAR_COVERAGE," + csv(item.dataOrigin())
					+ ",,active_collars,," + item.activeCollars() + ",current inventory snapshot");
			rows.add(context + ",COLLAR_COVERAGE," + csv(item.dataOrigin())
					+ ",,assigned_collars,," + item.assignedCollars() + ",current inventory snapshot");
			rows.add(context + ",COLLAR_COVERAGE," + csv(item.dataOrigin())
					+ ",,fresh_collars,," + item.freshCollars() + ",received telemetry within 24 hours");
			rows.add(context + ",COLLAR_COVERAGE," + csv(item.dataOrigin())
					+ ",,low_or_critical_battery_collars,," + item.lowOrCriticalBatteryCollars()
					+ ",uses persisted battery condition");
		}
		for (TelemetrySummary item : report.telemetry()) {
			rows.add(context + ",TELEMETRY," + csv(item.dataOrigin())
					+ ",,reading_count,," + item.readingCount() + ",");
			rows.add(context + ",TELEMETRY," + csv(item.dataOrigin())
					+ ",,animals_with_readings,," + item.animalsWithReadings() + ",resolved through recorded assignments");
			rows.add(context + ",TELEMETRY," + csv(item.dataOrigin())
					+ ",,animals_without_readings,," + item.animalsWithoutReadings()
					+ ",absence of readings does not prove a device was offline");
		}
		for (TelemetryTrendPoint item : report.telemetryTrend()) {
			addTelemetryTrend(rows, context, item, "reading_count", Long.toString(item.readingCount()),
					"reported readings");
			addTelemetryTrend(rows, context, item, "activity_percent_average",
					value(item.averageActivityPercent()), item.activityValueCount() + " reported values");
			addTelemetryTrend(rows, context, item, "temperature_c_average",
					value(item.averageTemperatureC()), item.temperatureValueCount() + " reported values");
			addTelemetryTrend(rows, context, item, "battery_percent_average",
					value(item.averageBatteryPercent()), item.batteryValueCount() + " reported values");
		}
		for (DetectionSummary item : report.detections()) {
			rows.add(context + ",HERD_GUARDIAN," + csv(item.dataOrigin())
					+ ",,detection_count," + csv(item.severity() + "/" + item.category())
					+ "," + item.detectionCount() + ",");
		}
		for (AlertSummary item : report.alerts()) {
			rows.add(context + ",HERD_GUARDIAN," + csv(item.dataOrigin())
					+ ",,alert_count," + csv(item.state() + "/" + item.severity())
					+ "," + item.alertCount() + ",");
		}
		for (MlAssessmentSummary item : report.mlAssessments()) {
			rows.add(context + ",ML_ASSESSMENTS," + csv(item.dataOrigin())
					+ ",,assessment_count," + csv(item.status()) + "," + item.assessmentCount() + ",");
			rows.add(context + ",ML_ASSESSMENTS," + csv(item.dataOrigin())
					+ ",,average_anomaly_score," + csv(item.status()) + ","
					+ value(item.averageAnomalyScore()) + ",score only; not a probability or diagnosis");
		}
		for (MlScorePoint item : report.mlScoreTrend()) {
			rows.add(context + ",ML_SCORE_TREND," + csv(item.dataOrigin()) + "," + item.date()
					+ ",average_anomaly_score,," + value(item.averageAnomalyScore())
					+ ",score only; " + item.scoredAssessmentCount() + " scored assessments");
		}
		addSmartCare(rows, context, report.smartCare());
		for (NotificationSummary item : report.smartResponse()) {
			rows.add(context + ",SMART_RESPONSE," + csv(item.dataOrigin())
					+ ",,notification_count," + csv(item.channel() + "/" + item.status())
					+ "," + item.notificationCount() + ",counts do not imply delivery");
		}
		for (IncidentSummary item : report.smartResponseIncidents()) {
			rows.add(context + ",SMART_RESPONSE_INCIDENTS," + csv(item.dataOrigin())
					+ ",,distinct_linked_incident_count," + csv(item.state() + "/" + item.severity())
					+ "," + item.incidentCount()
					+ ",distinct Herd Guardian alerts with persisted SmartResponse notifications");
		}
		for (String limitation : report.limitations()) {
			rows.add(context + ",LIMITATION,REPORT,,note,," + csv(limitation) + ",");
		}
		return String.join("\r\n", rows) + "\r\n";
	}

	private void addTelemetryTrend(
			List<String> rows, String context, TelemetryTrendPoint item,
			String metric, String value, String note) {
		rows.add(context + ",TELEMETRY_TREND," + csv(item.dataOrigin()) + "," + item.date()
				+ "," + metric + ",," + value + "," + csv(note));
	}

	private void addSmartCare(List<String> rows, String context, SmartCareSummary summary) {
		rows.add(context + ",SMARTCARE,USER_RECORDED,,health_profile_count,," + summary.healthProfileCount()
				+ ",user-entered records; no sensor origin");
		for (ProfileStatusCount item : summary.profileStatuses()) {
			rows.add(context + ",SMARTCARE,USER_RECORDED,,health_profile_status_count,"
					+ csv(item.status()) + "," + item.animalCount() + ",");
		}
		for (HealthRecordCount item : summary.healthRecords()) {
			rows.add(context + ",SMARTCARE,USER_RECORDED,,health_record_count,"
					+ csv(item.recordType()) + "," + item.recordCount() + ",");
		}
		rows.add(context + ",SMARTCARE,USER_RECORDED,,vaccination_record_count,,"
				+ summary.vaccinationRecordCount() + ",");
		rows.add(context + ",SMARTCARE,USER_RECORDED,,vaccinations_overdue_as_of_period_end,,"
				+ summary.overdueVaccinationsAsOfPeriodEnd() + ",based on recorded next due dates");
		rows.add(context + ",SMARTCARE,USER_RECORDED,,vaccinations_due_within_30_days,,"
				+ summary.vaccinationsDueWithin30DaysAfterPeriodEnd() + ",based on recorded next due dates");
		rows.add(context + ",SMARTCARE,USER_RECORDED,,treatment_record_count,,"
				+ summary.treatmentRecordCount() + ",");
		rows.add(context + ",SMARTCARE,USER_RECORDED,,active_treatments_as_of_period_end,,"
				+ summary.activeTreatmentsAsOfPeriodEnd() + ",");
		rows.add(context + ",SMARTCARE,USER_RECORDED,,veterinary_visit_count,,"
				+ summary.veterinaryVisitCount() + ",");
		rows.add(context + ",SMARTCARE,USER_RECORDED,,overdue_reminders_as_of_period_end,,"
				+ summary.overdueRemindersAsOfPeriodEnd() + ",persisted reminders; dispatch is not implied");
	}

	private static String value(Object value) {
		return value == null ? "" : csv(value.toString());
	}

	private static String csv(String value) {
		if (value == null) {
			return "";
		}
		return "\"" + value.replace("\"", "\"\"") + "\"";
	}
}
