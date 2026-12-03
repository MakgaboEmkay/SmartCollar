package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PastOrPresent;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.List;

public record VeterinaryVisitCreateRequest(
		@Size(max = 160) String veterinarianName,
		@Size(max = 160) String practiceName,
		@NotBlank @Size(max = 10000) String visitReason,
		@Size(max = 10000) String clinicalNotes,
		@Size(max = 10000) String findings,
		@Size(max = 10000) String recommendations,
		@NotNull @PastOrPresent LocalDate visitedOn,
		LocalDate followUpOn,
		@Size(max = 50) List<Long> relatedRecordIds) {

	@AssertTrue(message = "followUpOn must not be before visitedOn")
	public boolean isFollowUpDateValid() {
		return visitedOn == null || followUpOn == null || !followUpOn.isBefore(visitedOn);
	}
}
