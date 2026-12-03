package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;

@Entity
@Table(name = "health_treatment_revisions", uniqueConstraints = {
		@UniqueConstraint(name = "uq_treatment_revision_number",
				columnNames = { "treatment_record_id", "revision_number" })
}, indexes = {
		@Index(name = "idx_treatment_revision_history",
				columnList = "farm_id, animal_id, treatment_record_id, revision_number")
})
public class HealthTreatmentRevision {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "revision_id")
	private Long revisionId;

	@Column(name = "treatment_record_id", nullable = false)
	private Long treatmentRecordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "revision_number", nullable = false)
	private int revisionNumber;

	@Column(name = "previous_values_json", nullable = false, columnDefinition = "LONGTEXT")
	private String previousValuesJson;

	@Column(name = "changed_by", nullable = false)
	private Long changedBy;

	@Column(name = "changed_at", nullable = false, insertable = false, updatable = false)
	private Instant changedAt;

	protected HealthTreatmentRevision() {
	}

	public HealthTreatmentRevision(
			Long treatmentRecordId,
			Long farmId,
			Long animalId,
			int revisionNumber,
			String previousValuesJson,
			Long changedBy) {
		this.treatmentRecordId = treatmentRecordId;
		this.farmId = farmId;
		this.animalId = animalId;
		this.revisionNumber = revisionNumber;
		this.previousValuesJson = previousValuesJson;
		this.changedBy = changedBy;
	}

	public Long getRevisionId() { return revisionId; }
	public Long getTreatmentRecordId() { return treatmentRecordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public int getRevisionNumber() { return revisionNumber; }
	public String getPreviousValuesJson() { return previousValuesJson; }
	public Long getChangedBy() { return changedBy; }
	public Instant getChangedAt() { return changedAt; }
}
