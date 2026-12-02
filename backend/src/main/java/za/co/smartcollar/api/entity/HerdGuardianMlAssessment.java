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
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceResponse;

@Entity
@Table(name = "herd_guardian_ml_assessments", uniqueConstraints = {
		@UniqueConstraint(name = "uq_hg_ml_assessment_reading", columnNames = "reading_id")
}, indexes = {
		@Index(name = "idx_hg_ml_assessment_farm_animal_time",
				columnList = "farm_id, animal_id, measured_at")
})
public class HerdGuardianMlAssessment {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "assessment_id")
	private Long assessmentId;

	@Column(name = "reading_id", nullable = false)
	private Long readingId;

	@Column(name = "event_uuid", nullable = false, length = 36)
	private String eventUuid;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "assignment_id", nullable = false)
	private Long assignmentId;

	@Column(name = "status", nullable = false, length = 32)
	private String status;

	@Column(name = "failure_code", length = 40)
	private String failureCode;

	@Column(name = "model_version", length = 64)
	private String modelVersion;

	@Column(name = "anomaly_score", precision = 20, scale = 12)
	private BigDecimal anomalyScore;

	@Column(name = "risk_category", length = 32)
	private String riskCategory;

	@Column(name = "feature_deviations_json", columnDefinition = "TEXT")
	private String featureDeviationsJson;

	@Column(name = "explanation", length = 4096)
	private String explanation;

	@Column(name = "data_origin", nullable = false, length = 16)
	private String dataOrigin;

	@Column(name = "training_data_origin", length = 16)
	private String trainingDataOrigin;

	@Column(name = "training_dataset_version", length = 80)
	private String trainingDatasetVersion;

	@Column(name = "training_sample_count")
	private Integer trainingSampleCount;

	@Column(name = "calibrated_probability")
	private Boolean calibratedProbability;

	@Column(name = "model_trained_at")
	private Instant modelTrainedAt;

	@Column(name = "training_period_start")
	private Instant trainingPeriodStart;

	@Column(name = "training_period_end")
	private Instant trainingPeriodEnd;

	@Column(name = "measured_at", nullable = false)
	private Instant measuredAt;

	@Column(name = "received_at", nullable = false)
	private Instant receivedAt;

	@Column(name = "assessed_at", nullable = false)
	private Instant assessedAt;

	protected HerdGuardianMlAssessment() {
	}

	public HerdGuardianMlAssessment(
			TelemetryReading reading,
			Long animalId,
			MlInferenceOutcome outcome,
			String featureDeviationsJson,
			Instant assessedAt) {
		MlInferenceResponse response = outcome.response();
		this.readingId = reading.getReadingId();
		this.eventUuid = reading.getEventUuid();
		this.farmId = reading.getFarmId();
		this.animalId = animalId;
		this.collarId = reading.getCollarId();
		this.assignmentId = reading.getAssignmentId();
		this.status = outcome.status().name();
		this.failureCode = outcome.failureCode();
		this.dataOrigin = reading.getDataOrigin();
		this.measuredAt = reading.getMeasuredAt();
		this.receivedAt = reading.getReceivedAt();
		this.assessedAt = assessedAt;
		if (response != null) {
			this.modelVersion = response.modelVersion();
			this.anomalyScore = response.anomalyScore();
			this.riskCategory = response.riskCategory();
			this.featureDeviationsJson = featureDeviationsJson;
			this.explanation = response.explanation();
			this.trainingDataOrigin = response.provenance().trainingDataOrigin();
			this.trainingDatasetVersion = response.provenance().trainingDatasetVersion();
			this.trainingSampleCount = response.uncertainty().trainingSampleCount();
			this.calibratedProbability = response.uncertainty().calibratedProbability();
			this.modelTrainedAt = response.modelTrainedAt();
			this.trainingPeriodStart = response.trainingPeriodStart();
			this.trainingPeriodEnd = response.trainingPeriodEnd();
		}
	}

	public Long getAssessmentId() {
		return assessmentId;
	}

	public Long getReadingId() {
		return readingId;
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

	public Long getAssignmentId() {
		return assignmentId;
	}

	public String getStatus() {
		return status;
	}

	public String getFailureCode() {
		return failureCode;
	}

	public String getModelVersion() {
		return modelVersion;
	}

	public BigDecimal getAnomalyScore() {
		return anomalyScore;
	}

	public String getRiskCategory() {
		return riskCategory;
	}

	public String getFeatureDeviationsJson() {
		return featureDeviationsJson;
	}

	public String getExplanation() {
		return explanation;
	}

	public String getDataOrigin() {
		return dataOrigin;
	}

	public String getTrainingDataOrigin() {
		return trainingDataOrigin;
	}

	public String getTrainingDatasetVersion() {
		return trainingDatasetVersion;
	}

	public Integer getTrainingSampleCount() {
		return trainingSampleCount;
	}

	public Boolean getCalibratedProbability() {
		return calibratedProbability;
	}

	public Instant getModelTrainedAt() {
		return modelTrainedAt;
	}

	public Instant getTrainingPeriodStart() {
		return trainingPeriodStart;
	}

	public Instant getTrainingPeriodEnd() {
		return trainingPeriodEnd;
	}

	public Instant getMeasuredAt() {
		return measuredAt;
	}

	public Instant getReceivedAt() {
		return receivedAt;
	}

	public Instant getAssessedAt() {
		return assessedAt;
	}
}
