package za.co.smartcollar.api.herdguardian.dto;

import jakarta.validation.constraints.Size;

public record HerdGuardianAlertActionRequest(
		@Size(max = 1000, message = "Note must be 1000 characters or fewer") String note) {
}
