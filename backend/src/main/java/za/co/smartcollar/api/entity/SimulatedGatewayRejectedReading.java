package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;

@Entity
@Table(name = "simulated_gateway_rejected_readings", uniqueConstraints = {
		@UniqueConstraint(
				name = "uq_sim_gateway_rejected_event",
				columnNames = { "collar_id", "event_uuid" })
})
public class SimulatedGatewayRejectedReading {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "rejection_id")
	private Long rejectionId;

	@Column(name = "gateway_id", nullable = false, length = 36)
	private String gatewayId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "event_uuid", nullable = false, length = 36)
	private String eventUuid;

	@Column(name = "reason_code", nullable = false, length = 40)
	private String reasonCode;

	@Column(name = "status", nullable = false, length = 24)
	private String status = "REJECTED";

	@Column(name = "last_reported_at", nullable = false)
	private Instant lastReportedAt;

	protected SimulatedGatewayRejectedReading() {
	}

	public SimulatedGatewayRejectedReading(
			String gatewayId,
			Long farmId,
			Long collarId,
			String eventUuid,
			String reasonCode,
			Instant lastReportedAt) {
		this.gatewayId = gatewayId;
		this.farmId = farmId;
		this.collarId = collarId;
		this.eventUuid = eventUuid;
		report(reasonCode, lastReportedAt);
	}

	public Long getRejectionId() {
		return rejectionId;
	}

	public String getGatewayId() {
		return gatewayId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Long getCollarId() {
		return collarId;
	}

	public String getEventUuid() {
		return eventUuid;
	}

	public String getReasonCode() {
		return reasonCode;
	}

	public String getStatus() {
		return status;
	}

	public Instant getLastReportedAt() {
		return lastReportedAt;
	}

	public void report(String reasonCode, Instant reportedAt) {
		this.reasonCode = reasonCode;
		this.lastReportedAt = reportedAt;
		if (!"RETRY_REQUESTED".equals(status)) {
			status = "REJECTED";
		}
	}

	public void requestRetry() {
		status = "RETRY_REQUESTED";
	}

	public void markRetrying() {
		status = "RETRYING";
	}

	public void resolve() {
		status = "RESOLVED";
	}
}
