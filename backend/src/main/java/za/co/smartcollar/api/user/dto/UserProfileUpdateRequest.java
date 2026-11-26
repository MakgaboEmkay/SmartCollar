package za.co.smartcollar.api.user.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record UserProfileUpdateRequest(
		@NotBlank @Size(max = 150) String fullName,
		@Size(max = 32) String phoneNumber) {
}
