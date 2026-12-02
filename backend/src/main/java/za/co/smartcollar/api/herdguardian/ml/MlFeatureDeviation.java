package za.co.smartcollar.api.herdguardian.ml;

import java.math.BigDecimal;
import tools.jackson.databind.JsonNode;

public record MlFeatureDeviation(
		String feature,
		String unit,
		JsonNode observedValue,
		BigDecimal trainingMedian,
		BigDecimal differenceFromMedian,
		BigDecimal robustZScore,
		Boolean missing,
		BigDecimal trainingMissingRate,
		BigDecimal trainingFrequency,
		Boolean unseenCategory) {
}
