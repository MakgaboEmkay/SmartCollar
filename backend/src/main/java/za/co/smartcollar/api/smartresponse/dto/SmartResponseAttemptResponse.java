package za.co.smartcollar.api.smartresponse.dto;

import java.time.Instant;

public record SmartResponseAttemptResponse(
		Long attemptId,
		int attemptNumber,
		String outcome,
		String resultCode,
		Instant startedAt,
		Instant completedAt) {
}
