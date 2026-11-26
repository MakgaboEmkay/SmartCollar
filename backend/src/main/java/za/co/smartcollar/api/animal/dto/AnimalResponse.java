package za.co.smartcollar.api.animal.dto;

import java.time.Instant;
import java.time.LocalDate;
import za.co.smartcollar.api.entity.Animal;

public record AnimalResponse(
		Long id,
		Long farmId,
		String name,
		String tagIdentifier,
		String species,
		String breed,
		String sex,
		LocalDate dateOfBirth,
		String notes,
		Instant createdAt,
		Instant updatedAt) {

	public static AnimalResponse from(Long farmId, Animal animal) {
		return new AnimalResponse(
				animal.getId(),
				farmId,
				animal.getName(),
				animal.getTagIdentifier(),
				animal.getSpecies(),
				animal.getBreed(),
				animal.getSex(),
				animal.getDateOfBirth(),
				animal.getNotes(),
				animal.getCreatedAt(),
				animal.getUpdatedAt());
	}
}
