package za.co.smartcollar.api.herdguardian.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import za.co.smartcollar.api.herdguardian.ml.MlFeatureDeviation;

public record HerdGuardianMlAssessmentResponse(
		Long assessmentId,
		Long readingId,
		String eventUuid,
		Long farmId,
		Long animalId,
		Long collarId,
		Long assignmentId,
		String status,
		String failureCode,
		String modelVersion,
		BigDecimal anomalyScore,
		String riskCategory,
		List<MlFeatureDeviation> featureDeviations,
		String explanation,
		String dataOrigin,
		String trainingDataOrigin,
		String trainingDatasetVersion,
		Integer trainingSampleCount,
		Boolean calibratedProbability,
		Instant modelTrainedAt,
		Instant trainingPeriodStart,
		Instant trainingPeriodEnd,
		Instant measuredAt,
		Instant receivedAt,
		Instant assessedAt) {
}
