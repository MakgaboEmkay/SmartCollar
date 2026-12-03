package za.co.smartcollar.api.repository;

import java.math.BigDecimal;
import java.sql.Date;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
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
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.TelemetrySummary;
import za.co.smartcollar.api.smartinsights.SmartInsightsResponse.TelemetryTrendPoint;

@Repository
public class SmartInsightsRepository {

	private static final String READING_ORIGIN_FILTER = "(? = 'ALL' OR reading.data_origin = ?)";
	private static final String NOTIFICATION_ORIGIN_FILTER =
			"(? = 'ALL' OR reading.data_origin = ?)";

	private final JdbcTemplate jdbcTemplate;

	public SmartInsightsRepository(JdbcTemplate jdbcTemplate) {
		this.jdbcTemplate = jdbcTemplate;
	}

	public List<SpeciesCount> animalDistribution(Long farmId) {
		return jdbcTemplate.query("""
				SELECT species, COUNT(*) AS animal_count
				FROM animals
				WHERE farm_id = ?
				GROUP BY species
				ORDER BY species
				""", (row, index) -> new SpeciesCount(row.getString("species"), row.getLong("animal_count")),
				farmId);
	}

	public List<CollarCoverage> collarCoverage(
			Long farmId, Instant freshnessThreshold, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT collar.collar_type AS data_origin,
					COUNT(*) AS total_collars,
					SUM(CASE WHEN collar.is_active = TRUE THEN 1 ELSE 0 END) AS active_collars,
					SUM(CASE WHEN collar.animal_id IS NOT NULL THEN 1 ELSE 0 END) AS assigned_collars,
					SUM(CASE WHEN collar.is_active = TRUE AND collar.animal_id IS NOT NULL
						AND latest.reading_id IS NOT NULL AND latest.received_at >= ?
						THEN 1 ELSE 0 END) AS fresh_collars,
					SUM(CASE WHEN latest.reading_id IS NULL THEN 1 ELSE 0 END) AS collars_without_readings,
					SUM(CASE WHEN latest.battery_condition IN ('LOW', 'CRITICAL')
						THEN 1 ELSE 0 END) AS low_or_critical_battery_collars,
					AVG(latest.battery_percent) AS average_latest_battery_percent
				FROM collars collar
				LEFT JOIN collar_telemetry_readings latest
					ON latest.reading_id = (
						SELECT reading.reading_id
						FROM collar_telemetry_readings reading
						WHERE reading.farm_id = collar.farm_id
							AND reading.collar_id = collar.id
						ORDER BY reading.measured_at DESC, reading.reading_id DESC
						LIMIT 1
					)
				WHERE collar.farm_id = ?
					AND (? = 'ALL' OR collar.collar_type = ?)
				GROUP BY collar.collar_type
				ORDER BY collar.collar_type
				""", (row, index) -> new CollarCoverage(
				row.getString("data_origin"),
				row.getLong("total_collars"),
				row.getLong("active_collars"),
				row.getLong("assigned_collars"),
				row.getLong("fresh_collars"),
				row.getLong("collars_without_readings"),
				row.getLong("low_or_critical_battery_collars"),
				row.getBigDecimal("average_latest_battery_percent")),
				Timestamp.from(freshnessThreshold),
				farmId, dataOrigin, dataOrigin);
	}

	public List<TelemetrySummary> telemetrySummary(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin, long totalAnimals) {
		return jdbcTemplate.query("""
				SELECT reading.data_origin,
					COUNT(*) AS reading_count,
					COUNT(DISTINCT assignment.animal_id) AS animals_with_readings,
					COUNT(reading.activity_percent) AS activity_value_count,
					AVG(reading.activity_percent) AS average_activity_percent,
					COUNT(reading.temperature_c) AS temperature_value_count,
					AVG(reading.temperature_c) AS average_temperature_c,
					COUNT(reading.battery_percent) AS battery_value_count,
					AVG(reading.battery_percent) AS average_battery_percent,
					MAX(reading.measured_at) AS latest_measured_at,
					MAX(reading.received_at) AS latest_received_at
				FROM collar_telemetry_readings reading
				LEFT JOIN collar_animal_assignments assignment
					ON assignment.assignment_id = reading.assignment_id
					AND assignment.farm_id = reading.farm_id
					AND assignment.collar_id = reading.collar_id
				WHERE reading.farm_id = ?
					AND reading.measured_at >= ?
					AND reading.measured_at < ?
					AND (? = 'ALL' OR reading.data_origin = ?)
				GROUP BY reading.data_origin
				ORDER BY reading.data_origin
				""", (row, index) -> {
			long animalsWithReadings = row.getLong("animals_with_readings");
			return new TelemetrySummary(
					row.getString("data_origin"),
					row.getLong("reading_count"),
					animalsWithReadings,
					Math.max(0, totalAnimals - animalsWithReadings),
					row.getLong("activity_value_count"),
					row.getBigDecimal("average_activity_percent"),
					row.getLong("temperature_value_count"),
					row.getBigDecimal("average_temperature_c"),
					row.getLong("battery_value_count"),
					row.getBigDecimal("average_battery_percent"),
					instant(row, "latest_measured_at"),
					instant(row, "latest_received_at"));
		}, farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public List<TelemetryTrendPoint> telemetryTrend(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT DATE(reading.measured_at) AS period_date,
					reading.data_origin,
					COUNT(*) AS reading_count,
					COUNT(DISTINCT assignment.animal_id) AS animals_with_readings,
					COUNT(reading.activity_percent) AS activity_value_count,
					AVG(reading.activity_percent) AS average_activity_percent,
					COUNT(reading.temperature_c) AS temperature_value_count,
					AVG(reading.temperature_c) AS average_temperature_c,
					COUNT(reading.battery_percent) AS battery_value_count,
					AVG(reading.battery_percent) AS average_battery_percent
				FROM collar_telemetry_readings reading
				LEFT JOIN collar_animal_assignments assignment
					ON assignment.assignment_id = reading.assignment_id
					AND assignment.farm_id = reading.farm_id
					AND assignment.collar_id = reading.collar_id
				WHERE reading.farm_id = ?
					AND reading.measured_at >= ?
					AND reading.measured_at < ?
					AND (? = 'ALL' OR reading.data_origin = ?)
				GROUP BY DATE(reading.measured_at), reading.data_origin
				ORDER BY period_date, reading.data_origin
				""", (row, index) -> new TelemetryTrendPoint(
				localDate(row, "period_date"),
				row.getString("data_origin"),
				row.getLong("reading_count"),
				row.getLong("animals_with_readings"),
				row.getLong("activity_value_count"),
				row.getBigDecimal("average_activity_percent"),
				row.getLong("temperature_value_count"),
				row.getBigDecimal("average_temperature_c"),
				row.getLong("battery_value_count"),
				row.getBigDecimal("average_battery_percent")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public List<DetectionSummary> detectionSummary(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT reading.data_origin, detection.severity, detection.category,
					COUNT(*) AS detection_count
				FROM herd_guardian_detections detection
				JOIN collar_telemetry_readings reading
					ON reading.reading_id = detection.reading_id
					AND reading.farm_id = detection.farm_id
				WHERE detection.farm_id = ?
					AND detection.measured_at >= ?
					AND detection.measured_at < ?
					AND """ + READING_ORIGIN_FILTER + """
				GROUP BY reading.data_origin, detection.severity, detection.category
				ORDER BY reading.data_origin, detection.severity, detection.category
				""", (row, index) -> new DetectionSummary(
				row.getString("data_origin"),
				row.getString("severity"),
				row.getString("category"),
				row.getLong("detection_count")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public List<AlertSummary> alertSummary(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT reading.data_origin, alert.state, detection.severity,
					COUNT(*) AS alert_count
				FROM herd_guardian_alerts alert
				JOIN herd_guardian_detections detection
					ON detection.detection_id = alert.detection_id
					AND detection.farm_id = alert.farm_id
				JOIN collar_telemetry_readings reading
					ON reading.reading_id = detection.reading_id
					AND reading.farm_id = detection.farm_id
				WHERE alert.farm_id = ?
					AND alert.created_at >= ?
					AND alert.created_at < ?
					AND """ + READING_ORIGIN_FILTER + """
				GROUP BY reading.data_origin, alert.state, detection.severity
				ORDER BY reading.data_origin, alert.state, detection.severity
				""", (row, index) -> new AlertSummary(
				row.getString("data_origin"),
				row.getString("state"),
				row.getString("severity"),
				row.getLong("alert_count")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public List<MlAssessmentSummary> mlAssessmentSummary(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT data_origin, status,
					COUNT(*) AS assessment_count,
					COUNT(anomaly_score) AS scored_assessment_count,
					AVG(anomaly_score) AS average_anomaly_score
				FROM herd_guardian_ml_assessments
				WHERE farm_id = ?
					AND measured_at >= ?
					AND measured_at < ?
					AND (? = 'ALL' OR data_origin = ?)
				GROUP BY data_origin, status
				ORDER BY data_origin, status
				""", (row, index) -> new MlAssessmentSummary(
				row.getString("data_origin"),
				row.getString("status"),
				row.getLong("assessment_count"),
				row.getLong("scored_assessment_count"),
				row.getBigDecimal("average_anomaly_score")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public List<MlScorePoint> mlScoreTrend(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT DATE(measured_at) AS period_date, data_origin,
					COUNT(anomaly_score) AS scored_assessment_count,
					AVG(anomaly_score) AS average_anomaly_score
				FROM herd_guardian_ml_assessments
				WHERE farm_id = ?
					AND measured_at >= ?
					AND measured_at < ?
					AND (? = 'ALL' OR data_origin = ?)
				GROUP BY DATE(measured_at), data_origin
				ORDER BY period_date, data_origin
				""", (row, index) -> new MlScorePoint(
				localDate(row, "period_date"),
				row.getString("data_origin"),
				row.getLong("scored_assessment_count"),
				row.getBigDecimal("average_anomaly_score")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public long healthProfileCount(Long farmId) {
		return jdbcTemplate.queryForObject(
				"SELECT COUNT(*) FROM animal_health_profiles WHERE farm_id = ?", Long.class, farmId);
	}

	public List<ProfileStatusCount> profileStatuses(Long farmId) {
		return jdbcTemplate.query("""
				SELECT health_status, COUNT(*) AS animal_count
				FROM animal_health_profiles
				WHERE farm_id = ?
				GROUP BY health_status
				ORDER BY health_status
				""", (row, index) -> new ProfileStatusCount(
				row.getString("health_status"), row.getLong("animal_count")), farmId);
	}

	public List<HealthRecordCount> healthRecordCounts(Long farmId, Instant from, Instant toExclusive) {
		return jdbcTemplate.query("""
				SELECT record_type, COUNT(*) AS record_count
				FROM health_records
				WHERE farm_id = ?
					AND occurred_at >= ?
					AND occurred_at < ?
				GROUP BY record_type
				ORDER BY record_type
				""", (row, index) -> new HealthRecordCount(
				row.getString("record_type"), row.getLong("record_count")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive));
	}

	public long[] vaccinationSummary(Long farmId, LocalDate asOf, LocalDate upcomingEnd) {
		return jdbcTemplate.queryForObject("""
				SELECT COUNT(*) AS record_count,
					COUNT(DISTINCT animal_id) AS animals_with_records,
					SUM(CASE WHEN next_due_on IS NOT NULL AND next_due_on < ?
						THEN 1 ELSE 0 END) AS overdue_count,
					SUM(CASE WHEN next_due_on >= ? AND next_due_on < ?
						THEN 1 ELSE 0 END) AS upcoming_count
				FROM vaccination_records
				WHERE farm_id = ?
				""", (row, index) -> new long[] {
				row.getLong("record_count"),
				row.getLong("animals_with_records"),
				row.getLong("overdue_count"),
				row.getLong("upcoming_count")
		}, Date.valueOf(asOf), Date.valueOf(asOf), Date.valueOf(upcomingEnd), farmId);
	}

	public long[] treatmentSummary(Long farmId, LocalDate from, LocalDate to) {
		return jdbcTemplate.queryForObject("""
				SELECT SUM(CASE WHEN started_on <= ? AND (ended_on IS NULL OR ended_on >= ?)
						THEN 1 ELSE 0 END) AS period_count,
					SUM(CASE WHEN started_on <= ? AND (ended_on IS NULL OR ended_on >= ?)
						THEN 1 ELSE 0 END) AS active_count
				FROM treatment_records
				WHERE farm_id = ?
				""", (row, index) -> new long[] {
				row.getLong("period_count"),
				row.getLong("active_count")
		}, Date.valueOf(to), Date.valueOf(from), Date.valueOf(to), Date.valueOf(to), farmId);
	}

	public long veterinaryVisitCount(Long farmId, LocalDate from, LocalDate toExclusive) {
		return jdbcTemplate.queryForObject("""
				SELECT COUNT(*) FROM veterinary_visits
				WHERE farm_id = ? AND visited_on >= ? AND visited_on < ?
				""", Long.class, farmId, Date.valueOf(from), Date.valueOf(toExclusive));
	}

	public long[] reminderSummary(Long farmId, Instant asOfExclusive) {
		return jdbcTemplate.queryForObject("""
				SELECT SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END) AS pending_count,
					SUM(CASE WHEN status = 'PENDING' AND due_at < ? THEN 1 ELSE 0 END) AS overdue_count,
					SUM(CASE WHEN status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed_count,
					SUM(CASE WHEN status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled_count
				FROM health_reminders
				WHERE farm_id = ?
				""", (row, index) -> new long[] {
				row.getLong("pending_count"),
				row.getLong("overdue_count"),
				row.getLong("completed_count"),
				row.getLong("cancelled_count")
		}, Timestamp.from(asOfExclusive), farmId);
	}

	public List<NotificationSummary> notificationSummary(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT reading.data_origin, notification.channel, notification.status,
					COUNT(*) AS notification_count
				FROM smart_response_notifications notification
				JOIN herd_guardian_alerts alert
					ON alert.alert_id = notification.alert_id
					AND alert.farm_id = notification.farm_id
				JOIN herd_guardian_detections detection
					ON detection.detection_id = alert.detection_id
					AND detection.farm_id = alert.farm_id
				JOIN collar_telemetry_readings reading
					ON reading.reading_id = detection.reading_id
					AND reading.farm_id = detection.farm_id
				WHERE notification.farm_id = ?
					AND notification.created_at >= ?
					AND notification.created_at < ?
					AND """ + NOTIFICATION_ORIGIN_FILTER + """
				GROUP BY reading.data_origin, notification.channel, notification.status
				ORDER BY reading.data_origin, notification.channel, notification.status
				""", (row, index) -> new NotificationSummary(
				row.getString("data_origin"),
				row.getString("channel"),
				row.getString("status"),
				row.getLong("notification_count")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public List<IncidentSummary> smartResponseIncidentSummary(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return jdbcTemplate.query("""
				SELECT reading.data_origin, alert.state, detection.severity,
					COUNT(DISTINCT alert.alert_id) AS incident_count
				FROM smart_response_notifications notification
				JOIN herd_guardian_alerts alert
					ON alert.alert_id = notification.alert_id
					AND alert.farm_id = notification.farm_id
				JOIN herd_guardian_detections detection
					ON detection.detection_id = alert.detection_id
					AND detection.farm_id = alert.farm_id
				JOIN collar_telemetry_readings reading
					ON reading.reading_id = detection.reading_id
					AND reading.farm_id = detection.farm_id
				WHERE notification.farm_id = ?
					AND alert.created_at >= ?
					AND alert.created_at < ?
					AND """ + NOTIFICATION_ORIGIN_FILTER + """
				GROUP BY reading.data_origin, alert.state, detection.severity
				ORDER BY reading.data_origin, alert.state, detection.severity
				""", (row, index) -> new IncidentSummary(
				row.getString("data_origin"),
				row.getString("state"),
				row.getString("severity"),
				row.getLong("incident_count")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
	}

	public Map<String, Long> telemetryCounts(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return groupedCounts("""
				SELECT data_origin AS group_key, COUNT(*) AS group_count
				FROM collar_telemetry_readings
				WHERE farm_id = ? AND measured_at >= ? AND measured_at < ?
					AND (? = 'ALL' OR data_origin = ?)
				GROUP BY data_origin
				""", farmId, from, toExclusive, dataOrigin);
	}

	public Map<String, Long> detectionCounts(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return groupedCounts("""
				SELECT reading.data_origin AS group_key, COUNT(*) AS group_count
				FROM herd_guardian_detections detection
				JOIN collar_telemetry_readings reading
					ON reading.reading_id = detection.reading_id
					AND reading.farm_id = detection.farm_id
				WHERE detection.farm_id = ? AND detection.measured_at >= ? AND detection.measured_at < ?
					AND (? = 'ALL' OR reading.data_origin = ?)
				GROUP BY reading.data_origin
				""", farmId, from, toExclusive, dataOrigin);
	}

	public Map<String, Long> alertCounts(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return groupedCounts("""
				SELECT reading.data_origin AS group_key, COUNT(*) AS group_count
				FROM herd_guardian_alerts alert
				JOIN herd_guardian_detections detection
					ON detection.detection_id = alert.detection_id
					AND detection.farm_id = alert.farm_id
				JOIN collar_telemetry_readings reading
					ON reading.reading_id = detection.reading_id
					AND reading.farm_id = detection.farm_id
				WHERE alert.farm_id = ? AND alert.created_at >= ? AND alert.created_at < ?
					AND (? = 'ALL' OR reading.data_origin = ?)
				GROUP BY reading.data_origin
				""", farmId, from, toExclusive, dataOrigin);
	}

	public Map<String, Long> mlAssessmentCounts(
			Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		return groupedCounts("""
				SELECT data_origin AS group_key, COUNT(*) AS group_count
				FROM herd_guardian_ml_assessments
				WHERE farm_id = ? AND measured_at >= ? AND measured_at < ?
					AND (? = 'ALL' OR data_origin = ?)
				GROUP BY data_origin
				""", farmId, from, toExclusive, dataOrigin);
	}

	private Map<String, Long> groupedCounts(
			String sql, Long farmId, Instant from, Instant toExclusive, String dataOrigin) {
		List<Map.Entry<String, Long>> rows = jdbcTemplate.query(
				sql + " ORDER BY group_key",
				(row, index) -> Map.entry(row.getString("group_key"), row.getLong("group_count")),
				farmId, Timestamp.from(from), Timestamp.from(toExclusive), dataOrigin, dataOrigin);
		return rows.stream().collect(Collectors.toMap(
				Map.Entry::getKey, Map.Entry::getValue, (first, second) -> first));
	}

	private static Instant instant(ResultSet row, String name) throws SQLException {
		Timestamp value = row.getTimestamp(name);
		return value == null ? null : value.toInstant();
	}

	private static LocalDate localDate(ResultSet row, String name) throws SQLException {
		Date value = row.getDate(name);
		return value == null ? null : value.toLocalDate();
	}
}
