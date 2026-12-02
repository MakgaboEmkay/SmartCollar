package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "herd_guardian_detections", uniqueConstraints = {
		@UniqueConstraint(name = "uq_hg_detection_reading_category", columnNames = { "reading_id", "category" }),
		@UniqueConstraint(name = "uq_hg_detection_ml_assessment", columnNames = "ml_assessment_id")
}, indexes = {
		@Index(name = "idx_hg_detection_farm_animal_time", columnList = "farm_id, animal_id, detected_at"),
		@Index(name = "idx_hg_detection_alert_evidence", columnList = "alert_id, farm_id, measured_at, detection_id")
})
public class HerdGuardianDetection {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "detection_id")
	private Long detectionId;

	@Column(name = "reading_id", nullable = false)
	private Long readingId;

	@Column(name = "alert_id")
	private Long alertId;

	@Column(name = "ml_assessment_id")
	private Long mlAssessmentId;

	@Column(name = "event_uuid", nullable = false, length = 36)
	private String eventUuid;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "category", nullable = false, length = 40)
	private String category;

	@Column(name = "observed_value", nullable = false, length = 64)
	private String observedValue;

	@Column(name = "unit", nullable = false, length = 24)
	private String unit;

	@Column(name = "expected_median", precision = 20, scale = 8)
	private BigDecimal expectedMedian;

	@Column(name = "expected_lower_bound", precision = 20, scale = 8)
	private BigDecimal expectedLowerBound;

	@Column(name = "expected_upper_bound", precision = 20, scale = 8)
	private BigDecimal expectedUpperBound;

	@Column(name = "deviation_magnitude", precision = 20, scale = 8)
	private BigDecimal deviationMagnitude;

	@Column(name = "severity", nullable = false, length = 16)
	private String severity;

	@Column(name = "confidence", nullable = false, length = 16)
	private String confidence;

	@Column(name = "supporting_sample_count", nullable = false)
	private int supportingSampleCount;

	@Column(name = "measured_at", nullable = false)
	private Instant measuredAt;

	@Column(name = "detected_at", nullable = false, insertable = false, updatable = false)
	private Instant detectedAt;

	@Column(name = "historical", nullable = false)
	private boolean historical;

	@Column(name = "explanation", nullable = false, length = 1000)
	private String explanation;

	protected HerdGuardianDetection() {
	}

	public HerdGuardianDetection(
			Long readingId,
			String eventUuid,
			Long farmId,
			Long animalId,
			Long collarId,
			String category,
			String observedValue,
			String unit,
			BigDecimal expectedMedian,
			BigDecimal expectedLowerBound,
			BigDecimal expectedUpperBound,
			BigDecimal deviationMagnitude,
			String severity,
			String confidence,
			int supportingSampleCount,
			Instant measuredAt,
			boolean historical,
			String explanation) {
		this(readingId, eventUuid, farmId, animalId, collarId, category, observedValue, unit,
				expectedMedian, expectedLowerBound, expectedUpperBound, deviationMagnitude,
				severity, confidence, supportingSampleCount, measuredAt, historical, explanation, null);
	}

	public HerdGuardianDetection(
			Long readingId,
			String eventUuid,
			Long farmId,
			Long animalId,
			Long collarId,
			String category,
			String observedValue,
			String unit,
			BigDecimal expectedMedian,
			BigDecimal expectedLowerBound,
			BigDecimal expectedUpperBound,
			BigDecimal deviationMagnitude,
			String severity,
			String confidence,
			int supportingSampleCount,
			Instant measuredAt,
			boolean historical,
			String explanation,
			Long mlAssessmentId) {
		this.readingId = readingId;
		this.eventUuid = eventUuid;
		this.farmId = farmId;
		this.animalId = animalId;
		this.collarId = collarId;
		this.category = category;
		this.observedValue = observedValue;
		this.unit = unit;
		this.expectedMedian = expectedMedian;
		this.expectedLowerBound = expectedLowerBound;
		this.expectedUpperBound = expectedUpperBound;
		this.deviationMagnitude = deviationMagnitude;
		this.severity = severity;
		this.confidence = confidence;
		this.supportingSampleCount = supportingSampleCount;
		this.measuredAt = measuredAt;
		this.historical = historical;
		this.explanation = explanation;
		this.mlAssessmentId = mlAssessmentId;
	}

	public Long getDetectionId() {
		return detectionId;
	}

	public Long getReadingId() {
		return readingId;
	}

	public Long getAlertId() {
		return alertId;
	}

	public Long getMlAssessmentId() {
		return mlAssessmentId;
	}

	public String getEventUuid() {
		return eventUuid;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Long getAnimalId() {
		return animalId;
	}

	public Long getCollarId() {
		return collarId;
	}

	public String getCategory() {
		return category;
	}

	public String getObservedValue() {
		return observedValue;
	}

	public String getUnit() {
		return unit;
	}

	public BigDecimal getExpectedMedian() {
		return expectedMedian;
	}

	public BigDecimal getExpectedLowerBound() {
		return expectedLowerBound;
	}

	public BigDecimal getExpectedUpperBound() {
		return expectedUpperBound;
	}

	public BigDecimal getDeviationMagnitude() {
		return deviationMagnitude;
	}

	public String getSeverity() {
		return severity;
	}

	public String getConfidence() {
		return confidence;
	}

	public int getSupportingSampleCount() {
		return supportingSampleCount;
	}

	public Instant getMeasuredAt() {
		return measuredAt;
	}

	public Instant getDetectedAt() {
		return detectedAt;
	}

	public boolean isHistorical() {
		return historical;
	}

	public String getExplanation() {
		return explanation;
	}

	public void attachToAlert(Long alertId) {
		this.alertId = alertId;
	}
}
