package za.co.smartcollar.api.farm.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;

public record FarmMemberCreateRequest(
		@NotNull @Positive Long userId,
		@NotBlank @Pattern(regexp = "OWNER|ADMIN|STAFF|VIEWER") String role) {
}
