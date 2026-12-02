package za.co.smartcollar.api.herdguardian.dto;

import java.time.Instant;

public record HerdGuardianAlertResponseItem(
		Long responseId,
		Long userId,
		String action,
		String note,
		Instant createdAt) {
}
