package za.co.smartcollar.api.herdguardian.ml;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record MlInferenceResponse(
		Long animalId,
		Long farmId,
		Long collarId,
		Long assignmentId,
		UUID eventUuid,
		String modelVersion,
		Instant modelTrainedAt,
		Instant trainingPeriodStart,
		Instant trainingPeriodEnd,
		BigDecimal anomalyScore,
		String riskCategory,
		List<MlFeatureDeviation> featureDeviations,
		String explanation,
		Uncertainty uncertainty,
		Provenance provenance) {

	public record Uncertainty(
			Boolean calibratedProbability,
			String message,
			Integer trainingSampleCount) {
	}

	public record Provenance(
			String observedDataOrigin,
			String trainingDataOrigin,
			String trainingDatasetVersion,
			Instant measuredAt,
			Instant receivedAt,
			Long assignmentId,
			Long collarId,
			Boolean isSimulated) {
	}
}
