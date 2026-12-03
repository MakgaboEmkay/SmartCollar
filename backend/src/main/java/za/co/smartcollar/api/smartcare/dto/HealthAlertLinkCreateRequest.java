package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Positive;

public record HealthAlertLinkCreateRequest(
		@Positive Long alertId,
		@Positive Long detectionId) {

	@AssertTrue(message = "An alert ID or detection ID is required")
	public boolean isTargetProvided() {
		return alertId != null || detectionId != null;
	}
}
