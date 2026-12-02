package za.co.smartcollar.api.herdguardian.dto;

import java.math.BigDecimal;
import java.time.Instant;

public record HerdGuardianDetectionResponse(
		Long detectionId,
		Long readingId,
		String eventUuid,
		Long farmId,
		Long animalId,
		Long collarId,
		String category,
		String observedValue,
		String unit,
		BigDecimal expectedMedian,
		BigDecimal expectedLowerBound,
		BigDecimal expectedUpperBound,
		BigDecimal deviationMagnitude,
		String severity,
		String confidence,
		int supportingSampleCount,
		Instant measuredAt,
		Instant detectedAt,
		boolean historical,
		String explanation,
		String source,
		HerdGuardianMlAssessmentResponse mlAssessment) {
}
