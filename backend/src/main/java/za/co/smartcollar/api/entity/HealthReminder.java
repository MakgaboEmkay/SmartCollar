package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import java.time.Instant;
import za.co.smartcollar.api.smartcare.HealthReminderStatus;
import za.co.smartcollar.api.smartcare.HealthReminderType;

@Entity
@Table(name = "health_reminders", indexes = {
		@Index(name = "idx_health_reminder_due", columnList = "farm_id, status, due_at, reminder_id"),
		@Index(name = "idx_health_reminder_animal", columnList = "farm_id, animal_id, due_at, reminder_id")
})
public class HealthReminder {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "reminder_id")
	private Long reminderId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@Column(name = "animal_id", nullable = false)
	private Long animalId;

	@Column(name = "related_record_id")
	private Long relatedRecordId;

	@Enumerated(EnumType.STRING)
	@Column(name = "reminder_type", nullable = false, length = 32)
	private HealthReminderType reminderType;

	@Column(name = "title", nullable = false, length = 180)
	private String title;

	@Column(name = "details", columnDefinition = "TEXT")
	private String details;

	@Column(name = "due_at", nullable = false)
	private Instant dueAt;

	@Enumerated(EnumType.STRING)
	@Column(name = "status", nullable = false, length = 16)
	private HealthReminderStatus status;

	@Column(name = "completed_at")
	private Instant completedAt;

	@Column(name = "created_by", nullable = false)
	private Long createdBy;

	@Column(name = "updated_by", nullable = false)
	private Long updatedBy;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "updated_at", nullable = false, insertable = false, updatable = false)
	private Instant updatedAt;

	protected HealthReminder() {
	}

	public HealthReminder(
			Long farmId,
			Long animalId,
			Long relatedRecordId,
			HealthReminderType reminderType,
			String title,
			String details,
			Instant dueAt,
			Long userId) {
		this.farmId = farmId;
		this.animalId = animalId;
		this.relatedRecordId = relatedRecordId;
		this.reminderType = reminderType;
		this.title = title;
		this.details = details;
		this.dueAt = dueAt;
		this.status = HealthReminderStatus.PENDING;
		this.createdBy = userId;
		this.updatedBy = userId;
	}

	public void update(
			HealthReminderType reminderType, String title, String details, Instant dueAt, Long updatedBy) {
		this.reminderType = reminderType;
		this.title = title;
		this.details = details;
		this.dueAt = dueAt;
		this.updatedBy = updatedBy;
	}

	public void complete(Instant completedAt, Long updatedBy) {
		this.status = HealthReminderStatus.COMPLETED;
		this.completedAt = completedAt;
		this.updatedBy = updatedBy;
	}

	public void cancel(Long updatedBy) {
		this.status = HealthReminderStatus.CANCELLED;
		this.updatedBy = updatedBy;
	}

	public Long getReminderId() { return reminderId; }
	public Long getFarmId() { return farmId; }
	public Long getAnimalId() { return animalId; }
	public Long getRelatedRecordId() { return relatedRecordId; }
	public HealthReminderType getReminderType() { return reminderType; }
	public String getTitle() { return title; }
	public String getDetails() { return details; }
	public Instant getDueAt() { return dueAt; }
	public HealthReminderStatus getStatus() { return status; }
	public Instant getCompletedAt() { return completedAt; }
	public Long getCreatedBy() { return createdBy; }
	public Long getUpdatedBy() { return updatedBy; }
	public Instant getCreatedAt() { return createdAt; }
	public Instant getUpdatedAt() { return updatedAt; }
}
