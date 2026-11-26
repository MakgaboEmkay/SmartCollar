package za.co.smartcollar.api.farm.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record FarmMemberRoleRequest(
		@NotBlank @Pattern(regexp = "OWNER|ADMIN|STAFF|VIEWER") String role) {
}
