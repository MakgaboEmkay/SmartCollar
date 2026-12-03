package za.co.smartcollar.api.smartcare.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.HealthReminder;
import za.co.smartcollar.api.smartcare.HealthReminderStatus;

public record HealthReminderResponse(
		Long reminderId,
		Long farmId,
		Long animalId,
		Long relatedRecordId,
		String reminderType,
		String title,
		String details,
		Instant dueAt,
		String status,
		Instant completedAt,
		Long createdBy,
		Long updatedBy,
		Instant createdAt,
		Instant updatedAt) {

	public static HealthReminderResponse from(HealthReminder reminder, Instant now) {
		String visibleStatus = reminder.getStatus() == HealthReminderStatus.PENDING
				&& reminder.getDueAt().isBefore(now)
						? "OVERDUE"
						: reminder.getStatus().name();
		return new HealthReminderResponse(
				reminder.getReminderId(),
				reminder.getFarmId(),
				reminder.getAnimalId(),
				reminder.getRelatedRecordId(),
				reminder.getReminderType().name(),
				reminder.getTitle(),
				reminder.getDetails(),
				reminder.getDueAt(),
				visibleStatus,
				reminder.getCompletedAt(),
				reminder.getCreatedBy(),
				reminder.getUpdatedBy(),
				reminder.getCreatedAt(),
				reminder.getUpdatedAt());
	}
}
