package za.co.smartcollar.api.herdguardian.dto;

import java.time.Instant;
import java.util.List;

public record AnimalBaselineResponse(
		Long farmId,
		Long animalId,
		String algorithmVersion,
		String status,
		Instant windowStart,
		Instant windowEnd,
		Instant latestMeasurementAt,
		Instant createdAt,
		Instant updatedAt,
		List<AnimalBaselineMetricResponse> metrics) {
}
