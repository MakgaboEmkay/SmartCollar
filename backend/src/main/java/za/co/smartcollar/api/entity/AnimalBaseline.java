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
@Table(name = "herd_guardian_baselines", uniqueConstraints = {
		@UniqueConstraint(name = "uq_hg_baseline_animal_farm", columnNames = { "animal_id", "farm_id" })
})
public class AnimalBaseline {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "baseline_id")
	private Long baselineId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "algorithm_version", nullable = false, length = 32)
	private String algorithmVersion;

	@Column(name = "window_start", nullable = false)
	private Instant windowStart;

	@Column(name = "window_end", nullable = false)
	private Instant windowEnd;

	@Column(name = "latest_measurement_at")
	private Instant latestMeasurementAt;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected AnimalBaseline() {
	}

	public AnimalBaseline(
			Long farmId,
			Long animalId,
			String algorithmVersion,
			Instant windowStart,
			Instant windowEnd) {
		this.farmId = farmId;
		this.animalId = animalId;
		this.algorithmVersion = algorithmVersion;
		this.windowStart = windowStart;
		this.windowEnd = windowEnd;
	}

	public Long getBaselineId() {
		return baselineId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Long getAnimalId() {
		return animalId;
	}

	public String getAlgorithmVersion() {
		return algorithmVersion;
	}

	public Instant getWindowStart() {
		return windowStart;
	}

	public Instant getWindowEnd() {
		return windowEnd;
	}

	public Instant getLatestMeasurementAt() {
		return latestMeasurementAt;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getUpdatedAt() {
		return updatedAt;
	}

	public void refresh(
			String algorithmVersion,
			Instant windowStart,
			Instant windowEnd,
			Instant latestMeasurementAt) {
		this.algorithmVersion = algorithmVersion;
		this.windowStart = windowStart;
		this.windowEnd = windowEnd;
		this.latestMeasurementAt = latestMeasurementAt;
	}
}
