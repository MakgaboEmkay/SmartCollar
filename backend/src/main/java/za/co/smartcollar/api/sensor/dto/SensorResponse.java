package za.co.smartcollar.api.sensor.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.Sensor;

public record SensorResponse(
		Long id,
		Long farmId,
		Long collarId,
		String sensorKey,
		String sensorType,
		String unit,
		boolean enabled,
		Instant createdAt,
		Instant updatedAt) {

	public static SensorResponse from(Long farmId, Sensor sensor) {
		return new SensorResponse(
				sensor.getId(),
				farmId,
				sensor.getCollarId(),
				sensor.getSensorKey(),
				sensor.getSensorType(),
				sensor.getUnit(),
				sensor.isEnabled(),
				sensor.getCreatedAt(),
				sensor.getUpdatedAt());
	}
}
