package za.co.smartcollar.api.smartcare.dto;

import java.time.LocalDate;
import za.co.smartcollar.api.entity.VaccinationRecord;

public record VaccinationResponse(
		Long recordId,
		Long farmId,
		Long animalId,
		String vaccinationName,
		String vaccinationType,
		LocalDate administeredOn,
		LocalDate nextDueOn,
		String administrationStatus,
		String nextDueStatus,
		String productDetails,
		String administeredBy,
		String notes,
		String supportingReference) {

	public static VaccinationResponse from(VaccinationRecord vaccination, LocalDate today) {
		String dueStatus = vaccination.getNextDueOn() == null
				? "NOT_SCHEDULED"
				: vaccination.getNextDueOn().isBefore(today) ? "OVERDUE" : "UPCOMING";
		return new VaccinationResponse(
				vaccination.getRecordId(),
				vaccination.getFarmId(),
				vaccination.getAnimalId(),
				vaccination.getVaccinationName(),
				vaccination.getVaccinationType(),
				vaccination.getAdministeredOn(),
				vaccination.getNextDueOn(),
				"COMPLETED",
				dueStatus,
				vaccination.getProductDetails(),
				vaccination.getAdministeredBy(),
				vaccination.getNotes(),
				vaccination.getSupportingReference());
	}
}
