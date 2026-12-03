package za.co.smartcollar.api.smartcare.dto;

import java.time.LocalDate;
import java.util.List;
import za.co.smartcollar.api.entity.VeterinaryVisit;

public record VeterinaryVisitResponse(
		Long recordId,
		Long farmId,
		Long animalId,
		String veterinarianName,
		String practiceName,
		String visitReason,
		String clinicalNotes,
		String findings,
		String recommendations,
		LocalDate visitedOn,
		LocalDate followUpOn,
		List<Long> relatedRecordIds) {

	public static VeterinaryVisitResponse from(VeterinaryVisit visit, List<Long> relatedRecordIds) {
		return new VeterinaryVisitResponse(
				visit.getRecordId(),
				visit.getFarmId(),
				visit.getAnimalId(),
				visit.getVeterinarianName(),
				visit.getPracticeName(),
				visit.getVisitReason(),
				visit.getClinicalNotes(),
				visit.getFindings(),
				visit.getRecommendations(),
				visit.getVisitedOn(),
				visit.getFollowUpOn(),
				List.copyOf(relatedRecordIds));
	}
}
