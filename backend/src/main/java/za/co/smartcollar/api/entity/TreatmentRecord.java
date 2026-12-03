package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "treatment_records", uniqueConstraints = {
		@UniqueConstraint(name = "uq_treatment_record_context", columnNames = { "record_id", "farm_id", "animal_id" })
}, indexes = {
		@Index(name = "idx_treatment_farm_animal_started",
				columnList = "farm_id, animal_id, started_on, record_id")
})
public class TreatmentRecord {

	@Id
	@Column(name = "record_id")
	private Long recordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "treatment_reason", nullable = false, columnDefinition = "TEXT")
	private String treatmentReason;

	@Column(name = "treatment_description", nullable = false, columnDefinition = "TEXT")
	private String treatmentDescription;

	@Column(name = "medication_name", length = 160)
	private String medicationName;

	@Column(name = "dosage", length = 120)
	private String dosage;

	@Column(name = "administration_route", length = 80)
	private String administrationRoute;

	@Column(name = "frequency", length = 120)
	private String frequency;

	@Column(name = "started_on", nullable = false)
	private LocalDate startedOn;

	@Column(name = "ended_on")
	private LocalDate endedOn;

	@Column(name = "outcome", length = 80)
	private String outcome;

	@Column(name = "notes", columnDefinition = "TEXT")
	private String notes;

	@Column(name = "administered_by", length = 160)
	private String administeredBy;

	@Column(name = "updated_by", nullable = false)
	private Long updatedBy;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected TreatmentRecord() {
	}

	public TreatmentRecord(
			Long recordId,
			Long farmId,
			Long animalId,
			String treatmentReason,
			String treatmentDescription,
			String medicationName,
			String dosage,
			String administrationRoute,
			String frequency,
			LocalDate startedOn,
			LocalDate endedOn,
			String outcome,
			String notes,
			String administeredBy,
			Long updatedBy) {
		this.recordId = recordId;
		this.farmId = farmId;
		this.animalId = animalId;
		update(treatmentReason, treatmentDescription, medicationName, dosage,
				administrationRoute, frequency, startedOn, endedOn, outcome, notes, administeredBy, updatedBy);
	}

	public void update(
			String treatmentReason,
			String treatmentDescription,
			String medicationName,
			String dosage,
			String administrationRoute,
			String frequency,
			LocalDate startedOn,
			LocalDate endedOn,
			String outcome,
			String notes,
			String administeredBy,
			Long updatedBy) {
		this.treatmentReason = treatmentReason;
		this.treatmentDescription = treatmentDescription;
		this.medicationName = medicationName;
		this.dosage = dosage;
		this.administrationRoute = administrationRoute;
		this.frequency = frequency;
		this.startedOn = startedOn;
		this.endedOn = endedOn;
		this.outcome = outcome;
		this.notes = notes;
		this.administeredBy = administeredBy;
		this.updatedBy = updatedBy;
	}

	public Long getRecordId() { return recordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public String getTreatmentReason() { return treatmentReason; }
	public String getTreatmentDescription() { return treatmentDescription; }
	public String getMedicationName() { return medicationName; }
	public String getDosage() { return dosage; }
	public String getAdministrationRoute() { return administrationRoute; }
	public String getFrequency() { return frequency; }
	public LocalDate getStartedOn() { return startedOn; }
	public LocalDate getEndedOn() { return endedOn; }
	public String getOutcome() { return outcome; }
	public String getNotes() { return notes; }
	public String getAdministeredBy() { return administeredBy; }
	public Long getUpdatedBy() { return updatedBy; }
	public Instant getUpdatedAt() { return updatedAt; }
}
