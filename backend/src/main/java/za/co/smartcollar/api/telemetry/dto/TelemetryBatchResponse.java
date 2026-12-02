package za.co.smartcollar.api.telemetry.dto;

import java.util.List;

public record TelemetryBatchResponse(
		int acceptedCount,
		int duplicateCount,
		int rejectedCount,
		List<TelemetryReadingResult> results) {
}
