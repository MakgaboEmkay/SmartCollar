package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "simulated_gateways")
public class SimulatedGateway {

	@Id
	@Column(name = "gateway_id", nullable = false, length = 36)
	private String gatewayId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "name", nullable = false, length = 120)
	private String name;

	@Column(name = "is_active", nullable = false)
	private boolean active;

	@Column(name = "created_by", nullable = false)
	private Long createdBy;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected SimulatedGateway() {
	}

	public SimulatedGateway(String gatewayId, Long farmId, String name, Long createdBy) {
		this.gatewayId = gatewayId;
		this.farmId = farmId;
		this.name = name;
		this.createdBy = createdBy;
		this.active = true;
	}

	public String getGatewayId() {
		return gatewayId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public String getName() {
		return name;
	}

	public boolean isActive() {
		return active;
	}

	public Long getCreatedBy() {
		return createdBy;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getUpdatedAt() {
		return updatedAt;
	}
}
