package za.co.smartcollar.api.collar.dto;

import java.time.Instant;
import za.co.smartcollar.api.entity.Collar;

public record CollarResponse(
		Long id,
		Long farmId,
		Long animalId,
		String collarType,
		String deviceIdentifier,
		String name,
		boolean active,
		Instant lastSeenAt,
		Instant createdAt,
		Instant updatedAt) {

	public static CollarResponse from(Long farmId, Collar collar) {
		return new CollarResponse(
				collar.getId(),
				farmId,
				collar.getAnimalId(),
				collar.getCollarType(),
				collar.getDeviceIdentifier(),
				collar.getName(),
				collar.isActive(),
				collar.getLastSeenAt(),
				collar.getCreatedAt(),
				collar.getUpdatedAt());
	}
}
