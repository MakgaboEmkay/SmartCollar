package za.co.smartcollar.api.animal.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

public record AnimalRequest(
		@NotBlank @Size(max = 120) String name,
		@NotBlank @Size(max = 80) String species,
		@Size(max = 100) String tagIdentifier,
		@Size(max = 120) String breed,
		@Pattern(regexp = "FEMALE|MALE|UNKNOWN") String sex,
		LocalDate dateOfBirth,
		@Size(max = 10000) String notes) {
}
