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
import za.co.smartcollar.api.smartresponse.push.PushAttemptOutcome;

@Entity
@Table(name = "smart_response_push_attempts", uniqueConstraints = {
		@UniqueConstraint(
				name = "uq_sr_push_attempt_number",
				columnNames = { "push_delivery_id", "attempt_number" })
}, indexes = {
		@Index(
				name = "idx_sr_push_attempt_history",
				columnList = "push_delivery_id, started_at, push_attempt_id")
})
public class SmartResponsePushAttempt {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "push_attempt_id")
	private Long pushAttemptId;

	@Column(name = "push_delivery_id", nullable = false)
	private Long pushDeliveryId;

	@Column(name = "attempt_number", nullable = false)
	private int attemptNumber;

	@Enumerated(EnumType.STRING)
	@Column(name = "outcome", nullable = false, length = 24)
	private PushAttemptOutcome outcome;

	@Column(name = "result_code", length = 40)
	private String resultCode;

	@Column(name = "provider_message_id", length = 256)
	private String providerMessageId;

	@Column(name = "started_at", nullable = false)
	private Instant startedAt;

	@Column(name = "completed_at")
	private Instant completedAt;

	protected SmartResponsePushAttempt() {
	}

	public SmartResponsePushAttempt(Long pushDeliveryId, int attemptNumber, Instant startedAt) {
		this.pushDeliveryId = pushDeliveryId;
		this.attemptNumber = attemptNumber;
		this.startedAt = startedAt;
		this.outcome = PushAttemptOutcome.STARTED;
	}

	public Long getPushAttemptId() {
		return pushAttemptId;
	}

	public Long getPushDeliveryId() {
		return pushDeliveryId;
	}

	public int getAttemptNumber() {
		return attemptNumber;
	}

	public PushAttemptOutcome getOutcome() {
		return outcome;
	}

	public String getResultCode() {
		return resultCode;
	}

	public String getProviderMessageId() {
		return providerMessageId;
	}

	public Instant getStartedAt() {
		return startedAt;
	}

	public Instant getCompletedAt() {
		return completedAt;
	}

	public void complete(
			PushAttemptOutcome nextOutcome,
			String safeResultCode,
			String messageId,
			Instant at) {
		outcome = nextOutcome;
		resultCode = safeResultCode;
		providerMessageId = messageId;
		completedAt = at;
	}
}
