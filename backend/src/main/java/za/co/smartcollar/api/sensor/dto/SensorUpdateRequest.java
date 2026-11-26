package za.co.smartcollar.api.sensor.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record SensorUpdateRequest(
		@NotNull @Positive Long collarId,
		@NotBlank @Size(max = 64) String sensorKey,
		@NotBlank @Size(max = 64) String sensorType,
		@Size(max = 32) String unit,
		@NotNull Boolean enabled) {
}
