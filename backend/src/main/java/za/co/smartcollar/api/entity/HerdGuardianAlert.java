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
@Table(name = "herd_guardian_alerts", uniqueConstraints = {
		@UniqueConstraint(name = "uq_hg_alert_detection", columnNames = { "detection_id" }),
		@UniqueConstraint(name = "uq_hg_alert_id_farm", columnNames = { "alert_id", "farm_id" })
}, indexes = {
		@Index(name = "idx_hg_alert_farm_state_created", columnList = "farm_id, state, created_at"),
		@Index(name = "idx_hg_alert_farm_animal_created", columnList = "farm_id, animal_id, created_at"),
		@Index(name = "uq_hg_active_alert_category", columnList = "farm_id, animal_id, active_category", unique = true)
})
public class HerdGuardianAlert {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "alert_id")
	private Long alertId;

	@Column(name = "detection_id", nullable = false)
	private Long detectionId;

	@Column(name = "detection_category", nullable = false, length = 40)
	private String detectionCategory;

	@Column(name = "active_category", length = 40)
	private String activeCategory;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "state", nullable = false, length = 16)
	private String state = "ACTIVE";

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "acknowledged_at")
	private Instant acknowledgedAt;

	@Column(name = "resolved_at")
	private Instant resolvedAt;

	protected HerdGuardianAlert() {
	}

	public HerdGuardianAlert(
			Long detectionId, String detectionCategory, Long farmId, Long animalId, Long collarId) {
		this.detectionId = detectionId;
		this.detectionCategory = detectionCategory;
		this.activeCategory = detectionCategory;
		this.farmId = farmId;
		this.animalId = animalId;
		this.collarId = collarId;
	}

	public Long getAlertId() {
		return alertId;
	}

	public Long getDetectionId() {
		return detectionId;
	}

	public String getDetectionCategory() {
		return detectionCategory;
	}

	public String getActiveCategory() {
		return activeCategory;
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

	public String getState() {
		return state;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getAcknowledgedAt() {
		return acknowledgedAt;
	}

	public Instant getResolvedAt() {
		return resolvedAt;
	}

	public void acknowledge(Instant at) {
		this.state = "ACKNOWLEDGED";
		this.acknowledgedAt = at;
	}

	public void resolve(Instant at) {
		this.state = "RESOLVED";
		this.resolvedAt = at;
		this.activeCategory = null;
	}
}
