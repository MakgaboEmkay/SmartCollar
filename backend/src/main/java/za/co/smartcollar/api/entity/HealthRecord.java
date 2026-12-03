package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import za.co.smartcollar.api.smartcare.HealthRecordType;

@Entity
@Table(name = "health_records", uniqueConstraints = {
		@UniqueConstraint(name = "uq_health_record_context", columnNames = { "record_id", "farm_id", "animal_id" })
}, indexes = {
		@Index(name = "idx_health_record_farm_animal_time",
				columnList = "farm_id, animal_id, occurred_at, record_id"),
		@Index(name = "idx_health_record_type_time",
				columnList = "farm_id, animal_id, record_type, occurred_at")
})
public class HealthRecord {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "record_id")
	private Long recordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Enumerated(EnumType.STRING)
	@Column(name = "record_type", nullable = false, length = 24)
	private HealthRecordType recordType;

	@Column(name = "title", nullable = false, length = 180)
	private String title;

	@Column(name = "summary", columnDefinition = "TEXT")
	private String summary;

	@Column(name = "occurred_at", nullable = false)
	private Instant occurredAt;

	@Column(name = "created_by", nullable = false)
	private Long createdBy;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	protected HealthRecord() {
	}

	public HealthRecord(
			Long farmId,
			Long animalId,
			HealthRecordType recordType,
			String title,
			String summary,
			Instant occurredAt,
			Long createdBy) {
		this.farmId = farmId;
		this.animalId = animalId;
		this.recordType = recordType;
		this.title = title;
		this.summary = summary;
		this.occurredAt = occurredAt;
		this.createdBy = createdBy;
	}

	public Long getRecordId() { return recordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public HealthRecordType getRecordType() { return recordType; }
	public String getTitle() { return title; }
	public String getSummary() { return summary; }
	public Instant getOccurredAt() { return occurredAt; }
	public Long getCreatedBy() { return createdBy; }
	public Instant getCreatedAt() { return createdAt; }
}
