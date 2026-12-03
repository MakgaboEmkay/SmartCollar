package za.co.smartcollar.api.smartcare.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.HealthTreatmentRevision;

public record HealthTreatmentRevisionResponse(
		Long revisionId,
		Long treatmentRecordId,
		int revisionNumber,
		String previousValuesJson,
		Long changedBy,
		Instant changedAt) {

	public static HealthTreatmentRevisionResponse from(HealthTreatmentRevision revision) {
		return new HealthTreatmentRevisionResponse(
				revision.getRevisionId(),
				revision.getTreatmentRecordId(),
				revision.getRevisionNumber(),
				revision.getPreviousValuesJson(),
				revision.getChangedBy(),
				revision.getChangedAt());
	}
}
