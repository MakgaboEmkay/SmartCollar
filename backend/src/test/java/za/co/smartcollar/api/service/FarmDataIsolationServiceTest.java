package za.co.smartcollar.api.service;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.Optional;
import java.util.Set;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.SensorRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@ExtendWith(MockitoExtension.class)
class FarmDataIsolationServiceTest {

	private static final Long USER_ID = 1L;
	private static final Long AUTHORIZED_FARM_ID = 100L;
	private static final Long OTHER_FARM_RESOURCE_ID = 200L;

	@Mock
	private FarmAuthorizationService authorizationService;

	@Mock
	private AnimalRepository animalRepository;

	@Mock
	private CollarRepository collarRepository;

	@Mock
	private SensorRepository sensorRepository;

	@InjectMocks
	private AnimalService animalService;

	@InjectMocks
	private CollarService collarService;

	@InjectMocks
	private SensorService sensorService;

	@Test
	void cannotReadAnimalFromAnotherFarmByChangingItsId() {
		when(authorizationService.requireAccess(USER_ID, AUTHORIZED_FARM_ID))
				.thenReturn(new Farm("Authorized farm"));
		when(animalRepository.findByIdAndFarm_Id(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(Optional.empty());

		assertThrows(ResourceNotFoundException.class,
				() -> animalService.getAnimal(USER_ID, AUTHORIZED_FARM_ID, OTHER_FARM_RESOURCE_ID));
		verify(animalRepository).findByIdAndFarm_Id(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID);
	}

	@Test
	void cannotModifyCollarFromAnotherFarmByChangingItsId() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		when(collarRepository.findByIdAndFarm_IdForUpdate(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(Optional.empty());

		assertThrows(ResourceNotFoundException.class,
				() -> collarService.updateCollar(
						USER_ID, AUTHORIZED_FARM_ID, OTHER_FARM_RESOURCE_ID, null,
						"SIMULATED", "serial", "name", true));
		verify(collarRepository, never()).save(org.mockito.ArgumentMatchers.any());
	}

	@Test
	void cannotAssignAnotherFarmsAnimalToCollar() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		when(animalRepository.findByIdAndFarm_Id(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(Optional.empty());

		assertThrows(ResourceNotFoundException.class,
				() -> collarService.createCollar(
						USER_ID, AUTHORIZED_FARM_ID, OTHER_FARM_RESOURCE_ID, "SIMULATED", null, null));
		verify(collarRepository, never()).save(org.mockito.ArgumentMatchers.any());
	}

	@Test
	void cannotAssignAnotherFarmsCollarToSensor() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		when(collarRepository.findByIdAndFarm_IdForUpdate(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(Optional.empty());

		assertThrows(ResourceNotFoundException.class,
				() -> sensorService.createSensor(
						USER_ID, AUTHORIZED_FARM_ID, OTHER_FARM_RESOURCE_ID, "temperature", "TEMPERATURE", "C"));
		verify(sensorRepository, never()).save(org.mockito.ArgumentMatchers.any());
	}

	@Test
	void rejectsDuplicateAnimalTagWithinFarm() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		when(animalRepository.existsByFarm_IdAndTagIdentifier(AUTHORIZED_FARM_ID, "tag-1"))
				.thenReturn(true);

		assertThrows(ResourceConflictException.class,
				() -> animalService.createAnimal(USER_ID, AUTHORIZED_FARM_ID, "Animal", "CATTLE", "tag-1"));
		verify(animalRepository, never()).save(org.mockito.ArgumentMatchers.any());
	}

	@Test
	void rejectsDuplicateCollarSerialNumber() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		when(collarRepository.existsByDeviceIdentifier("serial-1")).thenReturn(true);

		assertThrows(ResourceConflictException.class,
				() -> collarService.createCollar(
						USER_ID, AUTHORIZED_FARM_ID, null, "SIMULATED", "serial-1", null));
		verify(collarRepository, never()).save(org.mockito.ArgumentMatchers.any());
	}

	@Test
	void refusesAnimalDeletionWhileCollarDependsOnIt() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		Animal animal = new Animal(new Farm("Authorized farm"), "Animal", "CATTLE");
		when(animalRepository.findByIdAndFarm_Id(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(Optional.of(animal));
		when(collarRepository.existsByAnimal_IdAndFarm_Id(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(true);

		assertThrows(ResourceConflictException.class,
				() -> animalService.deleteAnimal(USER_ID, AUTHORIZED_FARM_ID, OTHER_FARM_RESOURCE_ID));
		verify(animalRepository, never()).delete(org.mockito.ArgumentMatchers.any(Animal.class));
	}

	@Test
	void refusesCollarDeletionWhileSensorsDependOnIt() {
		when(authorizationService.requireRole(USER_ID, AUTHORIZED_FARM_ID,
				java.util.Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)))
				.thenReturn(new Farm("Authorized farm"));
		Collar collar = new Collar(new Farm("Authorized farm"), null, "SIMULATED");
		when(collarRepository.findByIdAndFarm_IdForUpdate(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(Optional.of(collar));
		when(sensorRepository.existsByCollar_IdAndFarm_Id(OTHER_FARM_RESOURCE_ID, AUTHORIZED_FARM_ID))
				.thenReturn(true);

		assertThrows(ResourceConflictException.class,
				() -> collarService.deleteCollar(USER_ID, AUTHORIZED_FARM_ID, OTHER_FARM_RESOURCE_ID));
		verify(collarRepository, never()).delete(org.mockito.ArgumentMatchers.any(Collar.class));
	}
}
