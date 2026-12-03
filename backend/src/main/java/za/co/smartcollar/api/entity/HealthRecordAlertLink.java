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
@Table(name = "health_record_alert_links", uniqueConstraints = {
		@UniqueConstraint(name = "uq_health_record_alert_link", columnNames = { "health_record_id", "alert_id" }),
		@UniqueConstraint(name = "uq_health_record_detection_link",
				columnNames = { "health_record_id", "detection_id" })
}, indexes = {
		@Index(name = "idx_health_record_alert_links_animal", columnList = "farm_id, animal_id, linked_at")
})
public class HealthRecordAlertLink {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "link_id")
	private Long linkId;

	@Column(name = "health_record_id", nullable = false)
	private Long healthRecordId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "alert_id")
	private Long alertId;

	@Column(name = "detection_id")
	private Long detectionId;

	@Column(name = "linked_by", nullable = false)
	private Long linkedBy;

	@Column(name = "linked_at", nullable = false, insertable = false, updatable = false)
	private Instant linkedAt;

	protected HealthRecordAlertLink() {
	}

	public HealthRecordAlertLink(
			Long healthRecordId,
			Long farmId,
			Long animalId,
			Long alertId,
			Long detectionId,
			Long linkedBy) {
		this.healthRecordId = healthRecordId;
		this.farmId = farmId;
		this.animalId = animalId;
		this.alertId = alertId;
		this.detectionId = detectionId;
		this.linkedBy = linkedBy;
	}

	public Long getLinkId() { return linkId; }
	public Long getHealthRecordId() { return healthRecordId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public Long getAlertId() { return alertId; }
	public Long getDetectionId() { return detectionId; }
	public Long getLinkedBy() { return linkedBy; }
	public Instant getLinkedAt() { return linkedAt; }
}
