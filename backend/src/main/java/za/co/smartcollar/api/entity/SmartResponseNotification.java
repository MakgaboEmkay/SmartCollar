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
import za.co.smartcollar.api.smartresponse.SmartResponseChannel;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationStatus;

@Entity
@Table(name = "smart_response_notifications", uniqueConstraints = {
		@UniqueConstraint(name = "uq_smart_response_idempotency", columnNames = { "idempotency_key" }),
		@UniqueConstraint(name = "uq_smart_response_recipient_stage",
				columnNames = { "alert_id", "recipient_user_id", "channel", "escalation_step" })
}, indexes = {
		@Index(name = "idx_smart_response_due", columnList = "status, next_attempt_at, notification_id"),
		@Index(name = "idx_smart_response_recipient", columnList = "farm_id, recipient_user_id, created_at"),
		@Index(name = "idx_smart_response_alert", columnList = "farm_id, alert_id, created_at")
})
public class SmartResponseNotification {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "notification_id")
	private Long notificationId;

	@Column(name = "alert_id", nullable = false)
	private Long alertId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "recipient_user_id", nullable = false)
	private Long recipientUserId;

	@Enumerated(EnumType.STRING)
	@Column(name = "channel", nullable = false, length = 16)
	private SmartResponseChannel channel;

	@Enumerated(EnumType.STRING)
	@Column(name = "status", nullable = false, length = 32)
	private SmartResponseNotificationStatus status;

	@Column(name = "escalation_step", nullable = false)
	private int escalationStep;

	@Column(name = "idempotency_key", nullable = false, length = 160)
	private String idempotencyKey;

	@Column(name = "scheduled_at", nullable = false)
	private Instant scheduledAt;

	@Column(name = "next_attempt_at", nullable = false)
	private Instant nextAttemptAt;

	@Column(name = "lease_until")
	private Instant leaseUntil;

	@Column(name = "attempt_count", nullable = false)
	private int attemptCount;

	@Column(name = "read_at")
	private Instant readAt;

	@Column(name = "confirmed_delivered_at")
	private Instant confirmedDeliveredAt;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	protected SmartResponseNotification() {
	}

	public SmartResponseNotification(
			Long alertId,
			Long farmId,
			Long recipientUserId,
			SmartResponseChannel channel,
			SmartResponseNotificationStatus status,
			int escalationStep,
			String idempotencyKey,
			Instant scheduledAt) {
		this.alertId = alertId;
		this.farmId = farmId;
		this.recipientUserId = recipientUserId;
		this.channel = channel;
		this.status = status;
		this.escalationStep = escalationStep;
		this.idempotencyKey = idempotencyKey;
		this.scheduledAt = scheduledAt;
		this.nextAttemptAt = scheduledAt;
	}

	public Long getNotificationId() {
		return notificationId;
	}

	public Long getAlertId() {
		return alertId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Long getRecipientUserId() {
		return recipientUserId;
	}

	public SmartResponseChannel getChannel() {
		return channel;
	}

	public SmartResponseNotificationStatus getStatus() {
		return status;
	}

	public int getEscalationStep() {
		return escalationStep;
	}

	public String getIdempotencyKey() {
		return idempotencyKey;
	}

	public Instant getScheduledAt() {
		return scheduledAt;
	}

	public Instant getNextAttemptAt() {
		return nextAttemptAt;
	}

	public Instant getLeaseUntil() {
		return leaseUntil;
	}

	public int getAttemptCount() {
		return attemptCount;
	}

	public Instant getReadAt() {
		return readAt;
	}

	public Instant getConfirmedDeliveredAt() {
		return confirmedDeliveredAt;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public void markRead(Instant at) {
		if (channel == SmartResponseChannel.IN_APP && readAt == null) {
			readAt = at;
		}
	}

	public void claim(Instant leaseExpiry) {
		status = SmartResponseNotificationStatus.SENDING;
		attemptCount++;
		leaseUntil = leaseExpiry;
	}

	public void deferUntil(Instant at) {
		status = SmartResponseNotificationStatus.QUEUED;
		nextAttemptAt = at;
		leaseUntil = null;
	}

	public void markDelivered(Instant at) {
		status = SmartResponseNotificationStatus.DELIVERED;
		confirmedDeliveredAt = at;
		leaseUntil = null;
	}

	public void markFailed() {
		status = SmartResponseNotificationStatus.FAILED;
		leaseUntil = null;
	}

	public void markCancelled() {
		if (status == SmartResponseNotificationStatus.QUEUED) {
			status = SmartResponseNotificationStatus.CANCELLED;
			leaseUntil = null;
		}
	}

	public void blockForMissingContact() {
		status = SmartResponseNotificationStatus.BLOCKED_NO_CONTACT;
		leaseUntil = null;
	}
}
