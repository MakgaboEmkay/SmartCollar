package za.co.smartcollar.api.smartcare.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.AnimalHealthProfile;

public record AnimalHealthProfileResponse(
		Long profileId,
		Long farmId,
		Long animalId,
		String healthStatus,
		String healthNotes,
		String knownAllergies,
		String healthConsiderations,
		Instant lastReviewedAt,
		Instant nextReviewAt,
		Long updatedBy,
		Instant createdAt,
		Instant updatedAt) {

	public static AnimalHealthProfileResponse from(AnimalHealthProfile profile) {
		return new AnimalHealthProfileResponse(
				profile.getProfileId(),
				profile.getFarmId(),
				profile.getAnimalId(),
				profile.getHealthStatus(),
				profile.getHealthNotes(),
				profile.getKnownAllergies(),
				profile.getHealthConsiderations(),
				profile.getLastReviewedAt(),
				profile.getNextReviewAt(),
				profile.getUpdatedBy(),
				profile.getCreatedAt(),
				profile.getUpdatedAt());
	}
}
