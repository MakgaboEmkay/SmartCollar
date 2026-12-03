package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "simulated_gateway_collar_assignments")
public class SimulatedGatewayCollarAssignment {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "assignment_id")
	private Long assignmentId;

	@Column(name = "gateway_id", nullable = false, length = 36)
	private String gatewayId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "assigned_at", nullable = false, insertable = false, updatable = false)
	private Instant assignedAt;

	protected SimulatedGatewayCollarAssignment() {
	}

	public SimulatedGatewayCollarAssignment(String gatewayId, Long farmId, Long collarId) {
		this.gatewayId = gatewayId;
		this.farmId = farmId;
		this.collarId = collarId;
	}

	public Long getAssignmentId() {
		return assignmentId;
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

	public Instant getAssignedAt() {
		return assignedAt;
	}
}
