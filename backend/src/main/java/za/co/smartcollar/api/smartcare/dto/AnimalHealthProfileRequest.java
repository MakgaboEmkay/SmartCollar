package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import za.co.smartcollar.api.smartcare.HealthProfileStatus;

public record AnimalHealthProfileRequest(
		@NotNull HealthProfileStatus healthStatus,
		@Size(max = 10000) String healthNotes,
		@Size(max = 10000) String knownAllergies,
		@Size(max = 10000) String healthConsiderations,
		Instant lastReviewedAt,
		Instant nextReviewAt) {

	@AssertTrue(message = "nextReviewAt must not be before lastReviewedAt")
	public boolean isReviewDateRangeValid() {
		return lastReviewedAt == null || nextReviewAt == null || !nextReviewAt.isBefore(lastReviewedAt);
	}
}
