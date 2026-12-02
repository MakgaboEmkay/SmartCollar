package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "collar_animal_assignments")
public class CollarAnimalAssignment {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "assignment_id")
	private Long assignmentId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "started_at", nullable = false)
	private Instant startedAt;

	@Column(name = "ended_at")
	private Instant endedAt;

	@Column(name = "start_time_known", nullable = false)
	private boolean startTimeKnown = true;

	protected CollarAnimalAssignment() {
	}

	public CollarAnimalAssignment(
			Long collarId, Long farmId, Long animalId, Instant startedAt, Instant endedAt) {
		this.collarId = collarId;
		this.farmId = farmId;
		this.animalId = animalId;
		this.startedAt = startedAt;
		this.endedAt = endedAt;
	}

	public Long getAssignmentId() {
		return assignmentId;
	}

	public Long getCollarId() {
		return collarId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Long getAnimalId() {
		return animalId;
	}

	public Instant getStartedAt() {
		return startedAt;
	}

	public Instant getEndedAt() {
		return endedAt;
	}

	public boolean isStartTimeKnown() { return startTimeKnown; }

	public void setEndedAt(Instant endedAt) { this.endedAt = endedAt; }

	public void setStartTimeKnown(boolean startTimeKnown) { this.startTimeKnown = startTimeKnown; }
}
