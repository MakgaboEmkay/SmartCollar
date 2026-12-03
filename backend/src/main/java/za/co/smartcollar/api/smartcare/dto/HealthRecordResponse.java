package za.co.smartcollar.api.smartcare.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.HealthRecord;

public record HealthRecordResponse(
		Long recordId,
		Long farmId,
		Long animalId,
		String recordType,
		String title,
		String summary,
		Instant occurredAt,
		Long createdBy,
		Instant createdAt) {

	public static HealthRecordResponse from(HealthRecord record) {
		return new HealthRecordResponse(
				record.getRecordId(),
				record.getFarmId(),
				record.getAnimalId(),
				record.getRecordType().name(),
				record.getTitle(),
				record.getSummary(),
				record.getOccurredAt(),
				record.getCreatedBy(),
				record.getCreatedAt());
	}
}
