package za.co.smartcollar.api.smartcare.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.HealthRecordAlertLink;

public record HealthAlertLinkResponse(
		Long linkId,
		Long healthRecordId,
		Long farmId,
		Long animalId,
		Long alertId,
		Long detectionId,
		Long linkedBy,
		Instant linkedAt) {

	public static HealthAlertLinkResponse from(HealthRecordAlertLink link) {
		return new HealthAlertLinkResponse(
				link.getLinkId(),
				link.getHealthRecordId(),
				link.getFarmId(),
				link.getAnimalId(),
				link.getAlertId(),
				link.getDetectionId(),
				link.getLinkedBy(),
				link.getLinkedAt());
	}
}
