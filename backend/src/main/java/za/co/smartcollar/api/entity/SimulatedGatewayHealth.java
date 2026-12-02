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

	protected SimulatedGatewayHealth() {
	}

	public SimulatedGatewayHealth(
			Long collarId,
			Long farmId,
			Instant lastReportedAt,
			int queuedTelemetryCount,
			int rejectedTelemetryCount) {
		this.collarId = collarId;
		this.farmId = farmId;
		report(lastReportedAt, queuedTelemetryCount, rejectedTelemetryCount);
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

	public void report(Instant reportedAt, int queuedCount, int rejectedCount) {
		lastReportedAt = reportedAt;
		queuedTelemetryCount = queuedCount;
		rejectedTelemetryCount = rejectedCount;
	}
}
