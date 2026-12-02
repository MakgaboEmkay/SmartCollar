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
import za.co.smartcollar.api.smartresponse.SmartResponseAttemptOutcome;

@Entity
@Table(name = "smart_response_notification_attempts", uniqueConstraints = {
		@UniqueConstraint(name = "uq_smart_response_attempt_number",
				columnNames = { "notification_id", "attempt_number" })
}, indexes = {
		@Index(name = "idx_smart_response_attempt_history",
				columnList = "notification_id, started_at, attempt_id")
})
public class SmartResponseNotificationAttempt {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "attempt_id")
	private Long attemptId;

	@Column(name = "notification_id", nullable = false)
	private Long notificationId;

	@Column(name = "attempt_number", nullable = false)
	private int attemptNumber;

	@Enumerated(EnumType.STRING)
	@Column(name = "outcome", nullable = false, length = 24)
	private SmartResponseAttemptOutcome outcome;

	@Column(name = "result_code", length = 40)
	private String resultCode;

	@Column(name = "started_at", nullable = false)
	private Instant startedAt;

	@Column(name = "completed_at")
	private Instant completedAt;

	protected SmartResponseNotificationAttempt() {
	}

	public SmartResponseNotificationAttempt(Long notificationId, int attemptNumber, Instant startedAt) {
		this.notificationId = notificationId;
		this.attemptNumber = attemptNumber;
		this.startedAt = startedAt;
		this.outcome = SmartResponseAttemptOutcome.STARTED;
	}

	public Long getAttemptId() {
		return attemptId;
	}

	public Long getNotificationId() {
		return notificationId;
	}

	public int getAttemptNumber() {
		return attemptNumber;
	}

	public SmartResponseAttemptOutcome getOutcome() {
		return outcome;
	}

	public String getResultCode() {
		return resultCode;
	}

	public Instant getStartedAt() {
		return startedAt;
	}

	public Instant getCompletedAt() {
		return completedAt;
	}

	public void complete(SmartResponseAttemptOutcome result, String code, Instant at) {
		outcome = result;
		resultCode = code;
		completedAt = at;
	}
}
