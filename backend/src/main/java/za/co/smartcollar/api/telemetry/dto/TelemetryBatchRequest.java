package za.co.smartcollar.api.telemetry.dto;

import java.util.List;

public record TelemetryBatchRequest(List<TelemetryReadingRequest> readings) {
}
