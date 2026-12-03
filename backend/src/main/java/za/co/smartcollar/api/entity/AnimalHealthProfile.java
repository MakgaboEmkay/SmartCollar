package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;

@Entity
@Table(name = "animal_health_profiles", uniqueConstraints = {
		@UniqueConstraint(name = "uq_animal_health_profile_animal", columnNames = { "animal_id", "farm_id" })
}, indexes = {
		@Index(name = "idx_animal_health_profile_review", columnList = "farm_id, next_review_at")
})
public class AnimalHealthProfile {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "profile_id")
	private Long profileId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "health_status", nullable = false, length = 32)
	private String healthStatus;

	@Column(name = "health_notes", columnDefinition = "TEXT")
	private String healthNotes;

	@Column(name = "known_allergies", columnDefinition = "TEXT")
	private String knownAllergies;

	@Column(name = "health_considerations", columnDefinition = "TEXT")
	private String healthConsiderations;

	@Column(name = "last_reviewed_at")
	private Instant lastReviewedAt;

	@Column(name = "next_review_at")
	private Instant nextReviewAt;

	@Column(name = "updated_by", nullable = false)
	private Long updatedBy;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected AnimalHealthProfile() {
	}

	public AnimalHealthProfile(
			Long farmId,
			Long animalId,
			String healthStatus,
			String healthNotes,
			String knownAllergies,
			String healthConsiderations,
			Instant lastReviewedAt,
			Instant nextReviewAt,
			Long updatedBy) {
		this.farmId = farmId;
		this.animalId = animalId;
		update(healthStatus, healthNotes, knownAllergies, healthConsiderations,
				lastReviewedAt, nextReviewAt, updatedBy);
	}

	public void update(
			String healthStatus,
			String healthNotes,
			String knownAllergies,
			String healthConsiderations,
			Instant lastReviewedAt,
			Instant nextReviewAt,
			Long updatedBy) {
		this.healthStatus = healthStatus;
		this.healthNotes = healthNotes;
		this.knownAllergies = knownAllergies;
		this.healthConsiderations = healthConsiderations;
		this.lastReviewedAt = lastReviewedAt;
		this.nextReviewAt = nextReviewAt;
		this.updatedBy = updatedBy;
	}

	public Long getProfileId() { return profileId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public String getHealthStatus() { return healthStatus; }
	public String getHealthNotes() { return healthNotes; }
	public String getKnownAllergies() { return knownAllergies; }
	public String getHealthConsiderations() { return healthConsiderations; }
	public Instant getLastReviewedAt() { return lastReviewedAt; }
	public Instant getNextReviewAt() { return nextReviewAt; }
	public Long getUpdatedBy() { return updatedBy; }
	public Instant getCreatedAt() { return createdAt; }
	public Instant getUpdatedAt() { return updatedAt; }
}
