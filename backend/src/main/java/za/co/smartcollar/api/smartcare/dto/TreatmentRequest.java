package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

public record TreatmentRequest(
		@NotBlank @Size(max = 10000) String treatmentReason,
		@NotBlank @Size(max = 10000) String treatmentDescription,
		@Size(max = 160) String medicationName,
		@Size(max = 120) String dosage,
		@Size(max = 80) String administrationRoute,
		@Size(max = 120) String frequency,
		@NotNull LocalDate startedOn,
		LocalDate endedOn,
		@Size(max = 80) String outcome,
		@Size(max = 10000) String notes,
		@Size(max = 160) String administeredBy) {

	@AssertTrue(message = "endedOn must not be before startedOn")
	public boolean isDateRangeValid() {
		return startedOn == null || endedOn == null || !endedOn.isBefore(startedOn);
	}
}
