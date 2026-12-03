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
@Table(name = "veterinary_visit_related_records", uniqueConstraints = {
		@UniqueConstraint(name = "uq_vet_visit_related",
				columnNames = { "visit_record_id", "related_record_id" })
}, indexes = {
		@Index(name = "idx_veterinary_visit_related_record",
				columnList = "farm_id, animal_id, related_record_id")
})
public class VeterinaryVisitRelatedRecord {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "related_link_id")
	private Long relatedLinkId;

	@Column(name = "visit_record_id", nullable = false)
	private Long visitRecordId;

	@Column(name = "related_record_id", nullable = false)
	private Long relatedRecordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "linked_by", nullable = false)
	private Long linkedBy;

	@Column(name = "linked_at", nullable = false, insertable = false, updatable = false)
	private Instant linkedAt;

	protected VeterinaryVisitRelatedRecord() {
	}

	public VeterinaryVisitRelatedRecord(
			Long visitRecordId, Long relatedRecordId, Long farmId, Long animalId, Long linkedBy) {
		this.visitRecordId = visitRecordId;
		this.relatedRecordId = relatedRecordId;
		this.farmId = farmId;
		this.animalId = animalId;
		this.linkedBy = linkedBy;
	}

	public Long getRelatedLinkId() { return relatedLinkId; }
	public Long getVisitRecordId() { return visitRecordId; }
	public Long getRelatedRecordId() { return relatedRecordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public Long getLinkedBy() { return linkedBy; }
	public Instant getLinkedAt() { return linkedAt; }
}
