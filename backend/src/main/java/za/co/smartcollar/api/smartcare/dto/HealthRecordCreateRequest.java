package za.co.smartcollar.api.smartcare.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;

public record HealthRecordCreateRequest(
		@NotBlank @Size(max = 180) String title,
		@Size(max = 10000) String summary,
		@NotNull Instant occurredAt) {
}
