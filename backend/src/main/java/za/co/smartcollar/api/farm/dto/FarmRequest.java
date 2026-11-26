package za.co.smartcollar.api.farm.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record FarmRequest(
		@NotBlank @Size(max = 150) String name,
		@Size(max = 500) String description,
		@Size(max = 255) String addressLine,
		@Size(max = 120) String locality,
		@Size(max = 120) String region,
		@Size(max = 120) String country) {
}
