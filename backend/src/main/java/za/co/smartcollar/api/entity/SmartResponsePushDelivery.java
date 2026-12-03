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
import za.co.smartcollar.api.smartresponse.push.PushDeliveryStatus;

@Entity
@Table(name = "smart_response_push_deliveries", uniqueConstraints = {
		@UniqueConstraint(
				name = "uq_sr_push_notification_device",
				columnNames = { "notification_id", "device_id" }),
		@UniqueConstraint(
				name = "uq_sr_push_idempotency",
				columnNames = { "idempotency_key" })
}, indexes = {
		@Index(
				name = "idx_sr_push_delivery_due",
				columnList = "status, next_attempt_at, push_delivery_id")
})
public class SmartResponsePushDelivery {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "push_delivery_id")
	private Long pushDeliveryId;

	@Column(name = "notification_id", nullable = false)
	private Long notificationId;

	@Column(name = "device_id", nullable = false)
	private Long deviceId;

	@Column(name = "idempotency_key", nullable = false, length = 200)
	private String idempotencyKey;

	@Enumerated(EnumType.STRING)
	@Column(name = "status", nullable = false, length = 16)
	private PushDeliveryStatus status;

	@Column(name = "attempt_count", nullable = false)
	private int attemptCount;

	@Column(name = "next_attempt_at", nullable = false)
	private Instant nextAttemptAt;

	@Column(name = "lease_until")
	private Instant leaseUntil;

	@Column(name = "provider_message_id", length = 256)
	private String providerMessageId;

	@Column(name = "submitted_at")
	private Instant submittedAt;

	@Column(name = "received_at")
	private Instant receivedAt;

	@Column(name = "opened_at")
	private Instant openedAt;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected SmartResponsePushDelivery() {
	}

	public SmartResponsePushDelivery(
			Long notificationId,
			Long deviceId,
			String idempotencyKey,
			Instant scheduledAt) {
		this.notificationId = notificationId;
		this.deviceId = deviceId;
		this.idempotencyKey = idempotencyKey;
		this.status = PushDeliveryStatus.QUEUED;
		this.nextAttemptAt = scheduledAt;
	}

	public Long getPushDeliveryId() {
		return pushDeliveryId;
	}

	public Long getNotificationId() {
		return notificationId;
	}

	public Long getDeviceId() {
		return deviceId;
	}

	public String getIdempotencyKey() {
		return idempotencyKey;
	}

	public PushDeliveryStatus getStatus() {
		return status;
	}

	public int getAttemptCount() {
		return attemptCount;
	}

	public Instant getNextAttemptAt() {
		return nextAttemptAt;
	}

	public Instant getLeaseUntil() {
		return leaseUntil;
	}

	public String getProviderMessageId() {
		return providerMessageId;
	}

	public Instant getSubmittedAt() {
		return submittedAt;
	}

	public Instant getReceivedAt() {
		return receivedAt;
	}

	public Instant getOpenedAt() {
		return openedAt;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public void claim(Instant leaseExpiry) {
		status = PushDeliveryStatus.SENDING;
		attemptCount++;
		leaseUntil = leaseExpiry;
	}

	public void markSubmitted(String messageId, Instant at) {
		providerMessageId = messageId;
		if (submittedAt == null) {
			submittedAt = at;
		}
		if (status != PushDeliveryStatus.RECEIVED) {
			status = PushDeliveryStatus.SUBMITTED;
		}
		leaseUntil = null;
	}

	public void markReceived(Instant at) {
		if (status == PushDeliveryStatus.SENDING
				|| status == PushDeliveryStatus.SUBMITTED
				|| status == PushDeliveryStatus.UNKNOWN) {
			status = PushDeliveryStatus.RECEIVED;
			if (submittedAt == null) {
				submittedAt = at;
			}
			receivedAt = at;
			leaseUntil = null;
		}
	}

	public void markOpened(Instant at) {
		if (status == PushDeliveryStatus.SENDING
				|| status == PushDeliveryStatus.SUBMITTED
				|| status == PushDeliveryStatus.UNKNOWN) {
			markReceived(at);
		}
		if (status == PushDeliveryStatus.RECEIVED && openedAt == null) {
			openedAt = at;
		}
	}

	public void deferUntil(Instant at) {
		status = PushDeliveryStatus.QUEUED;
		nextAttemptAt = at;
		leaseUntil = null;
	}

	public void markFailed() {
		status = PushDeliveryStatus.FAILED;
		leaseUntil = null;
	}

	public void markUnknown() {
		status = PushDeliveryStatus.UNKNOWN;
		leaseUntil = null;
	}

	public void markCancelled() {
		if (status == PushDeliveryStatus.QUEUED) {
			status = PushDeliveryStatus.CANCELLED;
			leaseUntil = null;
		}
	}
}
