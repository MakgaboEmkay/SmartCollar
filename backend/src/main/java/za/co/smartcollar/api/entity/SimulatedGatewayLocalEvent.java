package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "simulated_gateway_local_events")
public class SimulatedGatewayLocalEvent {

	@Id
	@Column(name = "event_uuid", nullable = false, length = 36)
	private String eventUuid;

	@Column(name = "gateway_id", nullable = false, length = 36)
	private String gatewayId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "event_type", nullable = false, length = 48)
	private String eventType = "SIMULATOR_TEST_ONLY";

	@Column(name = "occurred_at", nullable = false)
	private Instant occurredAt;

	@Column(name = "received_at", nullable = false, insertable = false, updatable = false)
	private Instant receivedAt;

	protected SimulatedGatewayLocalEvent() {
	}

	public SimulatedGatewayLocalEvent(
			String eventUuid,
			String gatewayId,
			Long farmId,
			Long collarId,
			Instant occurredAt) {
		this.eventUuid = eventUuid;
		this.gatewayId = gatewayId;
		this.farmId = farmId;
		this.collarId = collarId;
		this.occurredAt = occurredAt;
	}

	public String getEventUuid() {
		return eventUuid;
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

	public String getEventType() {
		return eventType;
	}

	public Instant getOccurredAt() {
		return occurredAt;
	}

	public Instant getReceivedAt() {
		return receivedAt;
	}
}
