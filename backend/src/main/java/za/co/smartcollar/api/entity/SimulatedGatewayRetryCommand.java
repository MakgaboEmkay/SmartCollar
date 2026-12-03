package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "simulated_gateway_retry_commands")
public class SimulatedGatewayRetryCommand {

	@Id
	@Column(name = "command_id", nullable = false, length = 36)
	private String commandId;

	@Column(name = "gateway_id", nullable = false, length = 36)
	private String gatewayId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "event_uuid", nullable = false, length = 36)
	private String eventUuid;

	@Column(name = "requested_by", nullable = false)
	private Long requestedBy;

	@Column(name = "requested_at", nullable = false, insertable = false, updatable = false)
	private Instant requestedAt;

	@Column(name = "status", nullable = false, length = 16)
	private String status = "PENDING";

	@Column(name = "applied_at")
	private Instant appliedAt;

	protected SimulatedGatewayRetryCommand() {
	}

	public SimulatedGatewayRetryCommand(
			String commandId,
			String gatewayId,
			Long farmId,
			Long collarId,
			String eventUuid,
			Long requestedBy) {
		this.commandId = commandId;
		this.gatewayId = gatewayId;
		this.farmId = farmId;
		this.collarId = collarId;
		this.eventUuid = eventUuid;
		this.requestedBy = requestedBy;
	}

	public String getCommandId() {
		return commandId;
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

	public Long getRequestedBy() {
		return requestedBy;
	}

	public Instant getRequestedAt() {
		return requestedAt;
	}

	public String getStatus() {
		return status;
	}

	public Instant getAppliedAt() {
		return appliedAt;
	}

	public void markApplied(Instant appliedAt) {
		status = "APPLIED";
		this.appliedAt = appliedAt;
	}
}
