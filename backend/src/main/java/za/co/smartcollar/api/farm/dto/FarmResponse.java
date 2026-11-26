package za.co.smartcollar.api.farm.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.Farm;

public record FarmResponse(
		Long id,
		String name,
		String description,
		String addressLine,
		String locality,
		String region,
		String country,
		Instant createdAt,
		Instant updatedAt) {

	public static FarmResponse from(Farm farm) {
		return new FarmResponse(
				farm.getId(),
				farm.getName(),
				farm.getDescription(),
				farm.getAddressLine(),
				farm.getLocality(),
				farm.getRegion(),
				farm.getCountry(),
				farm.getCreatedAt(),
				farm.getUpdatedAt());
	}
}
