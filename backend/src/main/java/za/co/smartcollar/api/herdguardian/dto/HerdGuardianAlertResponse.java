package za.co.smartcollar.api.herdguardian.dto;

import java.time.Instant;
import java.util.List;

public record HerdGuardianAlertResponse(
		Long alertId,
		Long farmId,
		Long animalId,
		Long collarId,
		String state,
		Instant createdAt,
		Instant acknowledgedAt,
		Instant resolvedAt,
		HerdGuardianDetectionResponse evidence,
		long supportingDetectionCount,
		List<HerdGuardianAlertResponseItem> responses) {
}
