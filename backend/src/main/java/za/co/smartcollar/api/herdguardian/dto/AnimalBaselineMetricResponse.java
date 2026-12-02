package za.co.smartcollar.api.herdguardian.dto;

import java.math.BigDecimal;

public record AnimalBaselineMetricResponse(
		String metric,
		String unit,
		Integer utcHour,
		String categoryValue,
		int sampleCount,
		int occurrenceCount,
		String status,
		String confidence,
		String confidenceBasis,
		BigDecimal median,
		BigDecimal medianAbsoluteDeviation,
		BigDecimal expectedLowerBound,
		BigDecimal expectedUpperBound,
		BigDecimal centerLatitude,
		BigDecimal centerLongitude) {
}
