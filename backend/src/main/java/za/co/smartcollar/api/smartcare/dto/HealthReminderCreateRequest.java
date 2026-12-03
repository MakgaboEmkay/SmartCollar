package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import za.co.smartcollar.api.smartcare.HealthReminderType;

public record HealthReminderCreateRequest(
		@NotNull HealthReminderType reminderType,
		@NotBlank @Size(max = 180) String title,
		@Size(max = 10000) String details,
		@NotNull Instant dueAt,
		@Positive Long relatedRecordId) {
}
