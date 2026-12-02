package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "collar_telemetry_readings")
public class TelemetryReading {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "reading_id")
	private Long readingId;

	@Column(name = "event_uuid", nullable = false, length = 36)
	private String eventUuid;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "assignment_id")
	private Long assignmentId;

	@Column(name = "data_origin", nullable = false, length = 16)
	private String dataOrigin;

	@Column(name = "measured_at", nullable = false)
	private Instant measuredAt;

	@Column(name = "received_at", nullable = false)
	private Instant receivedAt;

	@Column(name = "gps_latitude", precision = 9, scale = 6)
	private BigDecimal gpsLatitude;

	@Column(name = "gps_longitude", precision = 9, scale = 6)
	private BigDecimal gpsLongitude;

	@Column(name = "gps_fix_status", length = 16)
	private String gpsFixStatus;

	@Column(name = "activity_percent", precision = 5, scale = 2)
	private BigDecimal activityPercent;

	@Column(name = "movement_state", length = 16)
	private String movementState;

	@Column(name = "temperature_c", precision = 5, scale = 2)
	private BigDecimal temperatureC;

	@Column(name = "battery_percent", precision = 5, scale = 2)
	private BigDecimal batteryPercent;

	@Column(name = "battery_condition", length = 16)
	private String batteryCondition;

	@Column(name = "lora_communication_status", length = 20)
	private String loraCommunicationStatus;

	@Column(name = "lora_rssi_dbm")
	private Short loraRssiDbm;

	@Column(name = "esp32_status", length = 16)
	private String esp32Status;

	@Column(name = "schema_version", nullable = false)
	private short schemaVersion;

	protected TelemetryReading() {
	}

	public TelemetryReading(
			String eventUuid,
			Long collarId,
			Long farmId,
			Long assignmentId,
			String dataOrigin,
			Instant measuredAt,
			Instant receivedAt,
			BigDecimal gpsLatitude,
			BigDecimal gpsLongitude,
			String gpsFixStatus,
			BigDecimal activityPercent,
			String movementState,
			BigDecimal temperatureC,
			BigDecimal batteryPercent,
			String batteryCondition,
			String loraCommunicationStatus,
			Short loraRssiDbm,
			String esp32Status,
			short schemaVersion) {
		this.eventUuid = eventUuid;
		this.collarId = collarId;
		this.farmId = farmId;
		this.assignmentId = assignmentId;
		this.dataOrigin = dataOrigin;
		this.measuredAt = measuredAt;
		this.receivedAt = receivedAt;
		this.gpsLatitude = gpsLatitude;
		this.gpsLongitude = gpsLongitude;
		this.gpsFixStatus = gpsFixStatus;
		this.activityPercent = activityPercent;
		this.movementState = movementState;
		this.temperatureC = temperatureC;
		this.batteryPercent = batteryPercent;
		this.batteryCondition = batteryCondition;
		this.loraCommunicationStatus = loraCommunicationStatus;
		this.loraRssiDbm = loraRssiDbm;
		this.esp32Status = esp32Status;
		this.schemaVersion = schemaVersion;
	}

	public Long getReadingId() {
		return readingId;
	}

	public String getEventUuid() {
		return eventUuid;
	}

	public Long getCollarId() {
		return collarId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Long getAssignmentId() {
		return assignmentId;
	}

	public String getDataOrigin() {
		return dataOrigin;
	}

	public Instant getMeasuredAt() {
		return measuredAt;
	}

	public Instant getReceivedAt() {
		return receivedAt;
	}

	public BigDecimal getGpsLatitude() {
		return gpsLatitude;
	}

	public BigDecimal getGpsLongitude() {
		return gpsLongitude;
	}

	public String getGpsFixStatus() {
		return gpsFixStatus;
	}

	public BigDecimal getActivityPercent() {
		return activityPercent;
	}

	public String getMovementState() {
		return movementState;
	}

	public BigDecimal getTemperatureC() {
		return temperatureC;
	}

	public BigDecimal getBatteryPercent() {
		return batteryPercent;
	}

	public String getBatteryCondition() {
		return batteryCondition;
	}

	public String getLoraCommunicationStatus() {
		return loraCommunicationStatus;
	}

	public Short getLoraRssiDbm() {
		return loraRssiDbm;
	}

	public String getEsp32Status() {
		return esp32Status;
	}

	public short getSchemaVersion() {
		return schemaVersion;
	}
}
