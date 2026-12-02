package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "herd_guardian_alert_responses", indexes = {
		@Index(name = "idx_hg_alert_response_alert_created", columnList = "alert_id, created_at")
})
public class HerdGuardianAlertResponse {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "response_id")
	private Long responseId;

	@Column(name = "alert_id", nullable = false)
	private Long alertId;

	@Column(name = "user_id", nullable = false)
	private Long userId;

	@Column(name = "action", nullable = false, length = 16)
	private String action;

	@Column(name = "note", length = 1000)
	private String note;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	protected HerdGuardianAlertResponse() {
	}

	public HerdGuardianAlertResponse(Long alertId, Long userId, String action, String note) {
		this.alertId = alertId;
		this.userId = userId;
		this.action = action;
		this.note = note;
	}

	public Long getResponseId() {
		return responseId;
	}

	public Long getAlertId() {
		return alertId;
	}

	public Long getUserId() {
		return userId;
	}

	public String getAction() {
		return action;
	}

	public String getNote() {
		return note;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}
}
