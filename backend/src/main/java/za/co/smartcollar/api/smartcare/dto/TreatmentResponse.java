package za.co.smartcollar.api.smartcare.dto;

import java.time.Instant;
import java.time.LocalDate;
import za.co.smartcollar.api.entity.TreatmentRecord;

public record TreatmentResponse(
		Long recordId,
		Long farmId,
		Long animalId,
		String treatmentReason,
		String treatmentDescription,
		String medicationName,
		String dosage,
		String administrationRoute,
		String frequency,
		LocalDate startedOn,
		LocalDate endedOn,
		String outcome,
		String notes,
		String administeredBy,
		Long updatedBy,
		Instant updatedAt) {

	public static TreatmentResponse from(TreatmentRecord treatment) {
		return new TreatmentResponse(
				treatment.getRecordId(),
				treatment.getFarmId(),
				treatment.getAnimalId(),
				treatment.getTreatmentReason(),
				treatment.getTreatmentDescription(),
				treatment.getMedicationName(),
				treatment.getDosage(),
				treatment.getAdministrationRoute(),
				treatment.getFrequency(),
				treatment.getStartedOn(),
				treatment.getEndedOn(),
				treatment.getOutcome(),
				treatment.getNotes(),
				treatment.getAdministeredBy(),
				treatment.getUpdatedBy(),
				treatment.getUpdatedAt());
	}
}
