package za.co.smartcollar.api.collar.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record CollarUpdateRequest(
		@Positive Long animalId,
		@NotBlank @Pattern(regexp = "SIMULATED|PHYSICAL") String collarType,
		@Size(max = 128) String deviceIdentifier,
		@Size(max = 120) String name,
		@NotNull Boolean active) {
}
