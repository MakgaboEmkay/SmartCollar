package za.co.smartcollar.api.service;

import java.util.List;
import java.util.Set;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.SensorRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class CollarService {

	private static final Set<FarmRole> WRITERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF);
	private static final Set<String> COLLAR_TYPES = Set.of("SIMULATED", "PHYSICAL");

	private final FarmAuthorizationService authorizationService;
	private final AnimalRepository animalRepository;
	private final CollarRepository collarRepository;
	private final SensorRepository sensorRepository;
	private final CollarAnimalAssignmentRepository assignmentRepository;

	public CollarService(
			FarmAuthorizationService authorizationService,
			AnimalRepository animalRepository,
			CollarRepository collarRepository,
			SensorRepository sensorRepository,
			CollarAnimalAssignmentRepository assignmentRepository) {
		this.authorizationService = authorizationService;
		this.animalRepository = animalRepository;
		this.collarRepository = collarRepository;
		this.sensorRepository = sensorRepository;
		this.assignmentRepository = assignmentRepository;
	}

	@Transactional
	public Collar createCollar(
			Long userId, Long farmId, Long animalId, String collarType, String deviceIdentifier, String name) {
		Farm farm = authorizationService.requireRole(userId, farmId, WRITERS);
		validateCollarType(collarType);
		ensureDeviceIdentifierAvailable(deviceIdentifier, null);
		Animal animal = animalId == null ? null : findAnimalInFarm(animalId, farmId);
		Collar collar = new Collar(farm, animal, collarType);
		collar.setDeviceIdentifier(deviceIdentifier);
		collar.setName(name);
		collar = collarRepository.saveAndFlush(collar);
		if (animal != null) {
			startAssignment(collar, animal.getId(), Instant.now().truncatedTo(ChronoUnit.MICROS));
		}
		return collar;
	}

	@Transactional(readOnly = true)
	public List<Collar> findCollars(Long userId, Long farmId) {
		authorizationService.requireAccess(userId, farmId);
		return collarRepository.findAllByFarm_Id(farmId);
	}

	@Transactional(readOnly = true)
	public Page<Collar> findCollars(Long userId, Long farmId, Pageable pageable) {
		authorizationService.requireAccess(userId, farmId);
		return collarRepository.findAllByFarm_Id(farmId, pageable);
	}

	@Transactional(readOnly = true)
	public Collar getCollar(Long userId, Long farmId, Long collarId) {
		authorizationService.requireAccess(userId, farmId);
		return findCollarInFarm(collarId, farmId);
	}

	@Transactional
	public Collar updateCollar(
			Long userId,
			Long farmId,
			Long collarId,
			Long animalId,
			String collarType,
			String deviceIdentifier,
			String name,
			boolean active) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		Collar collar = findCollarForUpdate(collarId, farmId);
		validateCollarType(collarType);
		ensureDeviceIdentifierAvailable(deviceIdentifier, collarId);
		Animal animal = animalId == null ? null : findAnimalInFarm(animalId, farmId);
		Long previousAnimalId = collar.getAnimalId();
		if (!java.util.Objects.equals(previousAnimalId, animalId)) {
			Instant changedAt = Instant.now().truncatedTo(ChronoUnit.MICROS);
			assignmentRepository.findFirstByCollarIdAndFarmIdAndEndedAtIsNull(collarId, farmId)
					.ifPresent(current -> {
						if (!changedAt.isAfter(current.getStartedAt())) {
							throw new IllegalArgumentException("Assignment change must occur after its start time");
						}
						current.setEndedAt(changedAt);
						assignmentRepository.saveAndFlush(current);
					});
			if (animal != null) startAssignment(collar, animal.getId(), changedAt);
		}
		collar.setAnimal(animal);
		collar.setCollarType(collarType);
		collar.setDeviceIdentifier(deviceIdentifier);
		collar.setName(name);
		collar.setActive(active);
		return collarRepository.save(collar);
	}

	@Transactional
	public void deleteCollar(Long userId, Long farmId, Long collarId) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		Collar collar = findCollarForUpdate(collarId, farmId);
		if (sensorRepository.existsByCollar_IdAndFarm_Id(collarId, farmId)) {
			throw new ResourceConflictException("Collar cannot be deleted while sensors are assigned to it");
		}
		if (assignmentRepository.existsByCollarIdAndFarmId(collarId, farmId)) {
			throw new ResourceConflictException("Collar cannot be deleted while assignment history is retained");
		}
		collarRepository.delete(collar);
	}

	private Animal findAnimalInFarm(Long animalId, Long farmId) {
		return animalRepository.findByIdAndFarm_Id(animalId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Animal not found in this farm"));
	}

	private void startAssignment(Collar collar, Long animalId, Instant startedAt) {
		if (assignmentRepository.countOverlaps(collar.getId(), collar.getFarm().getId(), startedAt, null) > 0) {
			throw new ResourceConflictException("Assignment period overlaps an existing collar assignment");
		}
		assignmentRepository.save(new CollarAnimalAssignment(collar.getId(), collar.getFarm().getId(), animalId, startedAt, null));
	}

	private Collar findCollarInFarm(Long collarId, Long farmId) {
		return collarRepository.findByIdAndFarm_Id(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
	}

	private Collar findCollarForUpdate(Long collarId, Long farmId) {
		return collarRepository.findByIdAndFarm_IdForUpdate(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
	}

	private void ensureDeviceIdentifierAvailable(String deviceIdentifier, Long collarId) {
		if (deviceIdentifier == null) {
			return;
		}
		boolean duplicate = collarId == null
				? collarRepository.existsByDeviceIdentifier(deviceIdentifier)
				: collarRepository.existsByDeviceIdentifierAndIdNot(deviceIdentifier, collarId);
		if (duplicate) {
			throw new ResourceConflictException("Collar serial number is already in use");
		}
	}

	private void validateCollarType(String collarType) {
		if (collarType == null || !COLLAR_TYPES.contains(collarType)) {
			throw new IllegalArgumentException("Collar type must be SIMULATED or PHYSICAL");
		}
	}
}
