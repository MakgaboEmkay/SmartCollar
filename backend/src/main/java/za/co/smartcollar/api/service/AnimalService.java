package za.co.smartcollar.api.service;

import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class AnimalService {

	private static final Set<FarmRole> WRITERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF);

	private final FarmAuthorizationService authorizationService;
	private final AnimalRepository animalRepository;
	private final CollarRepository collarRepository;

	public AnimalService(
			FarmAuthorizationService authorizationService,
			AnimalRepository animalRepository,
			CollarRepository collarRepository) {
		this.authorizationService = authorizationService;
		this.animalRepository = animalRepository;
		this.collarRepository = collarRepository;
	}

	@Transactional
	public Animal createAnimal(Long userId, Long farmId, String name, String species, String tagIdentifier) {
		return createAnimal(userId, farmId, name, species, tagIdentifier, null, null, null, null);
	}

	@Transactional
	public Animal createAnimal(
			Long userId,
			Long farmId,
			String name,
			String species,
			String tagIdentifier,
			String breed,
			String sex,
			LocalDate dateOfBirth,
			String notes) {
		Farm farm = authorizationService.requireRole(userId, farmId, WRITERS);
		validateRequiredText(name, "Animal name");
		validateRequiredText(species, "Animal species");
		ensureTagAvailable(farmId, tagIdentifier, null);
		Animal animal = new Animal(farm, name, species);
		animal.setTagIdentifier(tagIdentifier);
		animal.setBreed(breed);
		animal.setSex(sex);
		animal.setDateOfBirth(dateOfBirth);
		animal.setNotes(notes);
		return animalRepository.save(animal);
	}

	@Transactional(readOnly = true)
	public List<Animal> findAnimals(Long userId, Long farmId) {
		authorizationService.requireAccess(userId, farmId);
		return animalRepository.findAllByFarm_Id(farmId);
	}

	@Transactional(readOnly = true)
	public Page<Animal> findAnimals(Long userId, Long farmId, Pageable pageable) {
		authorizationService.requireAccess(userId, farmId);
		return animalRepository.findAllByFarm_Id(farmId, pageable);
	}

	@Transactional(readOnly = true)
	public Animal getAnimal(Long userId, Long farmId, Long animalId) {
		authorizationService.requireAccess(userId, farmId);
		return findAnimalInFarm(animalId, farmId);
	}

	@Transactional
	public Animal updateAnimal(
			Long userId,
			Long farmId,
			Long animalId,
			String name,
			String species,
			String tagIdentifier,
			String breed,
			String sex,
			LocalDate dateOfBirth,
			String notes) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		Animal animal = findAnimalInFarm(animalId, farmId);
		validateRequiredText(name, "Animal name");
		validateRequiredText(species, "Animal species");
		ensureTagAvailable(farmId, tagIdentifier, animalId);
		animal.setName(name);
		animal.setSpecies(species);
		animal.setTagIdentifier(tagIdentifier);
		animal.setBreed(breed);
		animal.setSex(sex);
		animal.setDateOfBirth(dateOfBirth);
		animal.setNotes(notes);
		return animalRepository.save(animal);
	}

	@Transactional
	public void deleteAnimal(Long userId, Long farmId, Long animalId) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		Animal animal = findAnimalInFarm(animalId, farmId);
		if (collarRepository.existsByAnimal_IdAndFarm_Id(animalId, farmId)) {
			throw new ResourceConflictException("Animal cannot be deleted while collars are assigned to it");
		}
		animalRepository.delete(animal);
	}

	private Animal findAnimalInFarm(Long animalId, Long farmId) {
		return animalRepository.findByIdAndFarm_Id(animalId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Animal not found in this farm"));
	}

	private void ensureTagAvailable(Long farmId, String tagIdentifier, Long animalId) {
		if (tagIdentifier == null) {
			return;
		}
		boolean duplicate = animalId == null
				? animalRepository.existsByFarm_IdAndTagIdentifier(farmId, tagIdentifier)
				: animalRepository.existsByFarm_IdAndTagIdentifierAndIdNot(farmId, tagIdentifier, animalId);
		if (duplicate) {
			throw new ResourceConflictException("Animal tag number is already in use in this farm");
		}
	}

	private void validateRequiredText(String value, String fieldName) {
		if (!StringUtils.hasText(value)) {
			throw new IllegalArgumentException(fieldName + " must not be blank");
		}
	}
}
