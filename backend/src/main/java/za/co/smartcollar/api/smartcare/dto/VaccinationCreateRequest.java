package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PastOrPresent;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

public record VaccinationCreateRequest(
		@NotBlank @Size(max = 160) String vaccinationName,
		@Size(max = 80) String vaccinationType,
		@NotNull @PastOrPresent LocalDate administeredOn,
		LocalDate nextDueOn,
		@Size(max = 10000) String productDetails,
		@Size(max = 160) String administeredBy,
		@Size(max = 10000) String notes,
		@Size(max = 255) String supportingReference) {

	@AssertTrue(message = "nextDueOn must not be before administeredOn")
	public boolean isDueDateValid() {
		return administeredOn == null || nextDueOn == null || !nextDueOn.isBefore(administeredOn);
	}
}
