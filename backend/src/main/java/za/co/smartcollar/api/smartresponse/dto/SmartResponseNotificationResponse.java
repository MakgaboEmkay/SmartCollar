package za.co.smartcollar.api.smartresponse.dto;

import java.time.Instant;
import java.util.List;

public record SmartResponseNotificationResponse(
		Long notificationId,
		Long farmId,
		Long alertId,
		String channel,
		String status,
		int escalationStep,
		Instant scheduledAt,
		Instant nextAttemptAt,
		Instant createdAt,
		Instant readAt,
		Instant confirmedDeliveredAt,
		int attemptCount,
		List<SmartResponseAttemptResponse> attempts) {
}
