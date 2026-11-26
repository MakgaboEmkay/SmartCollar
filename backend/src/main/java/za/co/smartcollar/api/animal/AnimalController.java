package za.co.smartcollar.api.animal;

import java.net.URI;
import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.animal.dto.AnimalRequest;
import za.co.smartcollar.api.animal.dto.AnimalResponse;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.service.AnimalService;

@RestController
@RequestMapping("/api/farms/{farmId}/animals")
public class AnimalController {

	private final AnimalService animalService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public AnimalController(AnimalService animalService, AuthenticatedUserIdService authenticatedUserIdService) {
		this.animalService = animalService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public PageResponse<AnimalResponse> findAnimals(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Page<Animal> animals = animalService.findAnimals(userId, farmId, Pagination.byId(page, size));
		return PageResponse.from(animals, animal -> AnimalResponse.from(farmId, animal));
	}

	@PostMapping
	public ResponseEntity<AnimalResponse> createAnimal(
			@PathVariable Long farmId,
			@Valid @RequestBody AnimalRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Animal animal = animalService.createAnimal(
				userId,
				farmId,
				request.name(),
				request.species(),
				request.tagIdentifier(),
				request.breed(),
				request.sex(),
				request.dateOfBirth(),
				request.notes());
		return ResponseEntity.created(URI.create(
				"/api/farms/" + farmId + "/animals/" + animal.getId()))
				.body(AnimalResponse.from(farmId, animal));
	}

	@GetMapping("/{animalId}")
	public AnimalResponse getAnimal(@PathVariable Long farmId, @PathVariable Long animalId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return AnimalResponse.from(farmId, animalService.getAnimal(userId, farmId, animalId));
	}

	@PutMapping("/{animalId}")
	public AnimalResponse updateAnimal(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody AnimalRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Animal animal = animalService.updateAnimal(
				userId,
				farmId,
				animalId,
				request.name(),
				request.species(),
				request.tagIdentifier(),
				request.breed(),
				request.sex(),
				request.dateOfBirth(),
				request.notes());
		return AnimalResponse.from(farmId, animal);
	}

	@DeleteMapping("/{animalId}")
	public ResponseEntity<Void> deleteAnimal(@PathVariable Long farmId, @PathVariable Long animalId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		animalService.deleteAnimal(userId, farmId, animalId);
		return ResponseEntity.noContent().build();
	}
}
