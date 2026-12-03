package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "simulated_gateway_health")
public class SimulatedGatewayHealth {

	@Id
	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "last_reported_at", nullable = false)
	private Instant lastReportedAt;

	@Column(name = "queued_telemetry_count", nullable = false)
	private int queuedTelemetryCount;

	@Column(name = "rejected_telemetry_count", nullable = false)
	private int rejectedTelemetryCount;

	@Column(name = "oldest_pending_at")
	private Instant oldestPendingAt;

	@Column(name = "last_successful_sync_at")
	private Instant lastSuccessfulSyncAt;

	@Column(name = "gateway_id", length = 36)
	private String gatewayId;

	@Column(name = "local_event_count", nullable = false)
	private int localEventCount;

	@Column(name = "synchronization_failure_count", nullable = false)
	private int synchronizationFailureCount;

	protected SimulatedGatewayHealth() {
	}

	public SimulatedGatewayHealth(
			Long collarId,
			Long farmId,
			Instant lastReportedAt,
			int queuedTelemetryCount,
			int rejectedTelemetryCount,
			Instant oldestPendingAt,
			Instant lastSuccessfulSyncAt,
			String gatewayId,
			int localEventCount,
			int synchronizationFailureCount) {
		this.collarId = collarId;
		this.farmId = farmId;
		report(
				lastReportedAt,
				queuedTelemetryCount,
				rejectedTelemetryCount,
				oldestPendingAt,
				lastSuccessfulSyncAt,
				gatewayId,
				localEventCount,
				synchronizationFailureCount);
	}

	public Long getCollarId() {
		return collarId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Instant getLastReportedAt() {
		return lastReportedAt;
	}

	public int getQueuedTelemetryCount() {
		return queuedTelemetryCount;
	}

	public int getRejectedTelemetryCount() {
		return rejectedTelemetryCount;
	}

	public Instant getOldestPendingAt() {
		return oldestPendingAt;
	}

	public Instant getLastSuccessfulSyncAt() {
		return lastSuccessfulSyncAt;
	}

	public String getGatewayId() {
		return gatewayId;
	}

	public int getLocalEventCount() {
		return localEventCount;
	}

	public int getSynchronizationFailureCount() {
		return synchronizationFailureCount;
	}

	public void report(
			Instant reportedAt,
			int queuedCount,
			int rejectedCount,
			Instant oldestPendingAt,
			Instant lastSuccessfulSyncAt,
			String gatewayId,
			int localEventCount,
			int synchronizationFailureCount) {
		lastReportedAt = reportedAt;
		queuedTelemetryCount = queuedCount;
		rejectedTelemetryCount = rejectedCount;
		this.oldestPendingAt = oldestPendingAt;
		this.lastSuccessfulSyncAt = lastSuccessfulSyncAt;
		this.gatewayId = gatewayId;
		this.localEventCount = localEventCount;
		this.synchronizationFailureCount = synchronizationFailureCount;
	}
}
