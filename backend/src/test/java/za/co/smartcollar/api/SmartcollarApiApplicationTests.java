package za.co.smartcollar.api;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.Sensor;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FarmRepository;
import za.co.smartcollar.api.repository.SensorRepository;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.service.FarmMemberService;

@SpringBootTest
@Transactional
class SmartcollarApiApplicationTests {

	@Autowired
	private UserRepository userRepository;

	@Autowired
	private FarmRepository farmRepository;

	@Autowired
	private FarmMemberRepository farmMemberRepository;

	@Autowired
	private AnimalRepository animalRepository;

	@Autowired
	private CollarRepository collarRepository;

	@Autowired
	private SensorRepository sensorRepository;

	@Autowired
	private FarmMemberService farmMemberService;

	@Test
	void contextLoads() {
	}

	@Test
	void persistsEntitiesAndResolvesFarmScopedRelationships() {
		String uniqueId = UUID.randomUUID().toString();
		User user = userRepository.saveAndFlush(
				new User(uniqueId + "@example.test", "test-hash", "Test User"));
		Farm farm = farmRepository.saveAndFlush(new Farm("Test Farm " + uniqueId));
		FarmMember membership = farmMemberRepository.saveAndFlush(new FarmMember(farm, user, "OWNER"));
		Animal animal = new Animal(farm, "Test animal", "CATTLE");
		animal.setTagIdentifier("tag-" + uniqueId);
		animal = animalRepository.saveAndFlush(animal);
		Collar collar = new Collar(farm, animal, "SIMULATED");
		collar.setName("Test collar");
		collar.setDeviceIdentifier("serial-" + uniqueId);
		collar = collarRepository.saveAndFlush(collar);
		Sensor sensor = sensorRepository.saveAndFlush(
				new Sensor(farm, collar, "temperature", "TEMPERATURE"));

		assertThat(userRepository.findByEmail(user.getEmail())).contains(user);
		assertThat(farmRepository.findDistinctByMembers_User_Id(user.getId()))
				.extracting(Farm::getId)
				.contains(farm.getId());
		assertThat(farmRepository.findByIdForUpdate(farm.getId())).contains(farm);
		assertThat(farmMemberRepository.findAllByFarm_Id(farm.getId()))
				.extracting(FarmMember::getRole)
				.containsExactly("OWNER");
		assertThat(farmMemberRepository.findAllByUser_Id(user.getId())).contains(membership);
		assertThat(farmMemberRepository.countByFarm_Id(farm.getId())).isEqualTo(1);
		assertThat(farmMemberRepository.countByFarm_IdAndRole(farm.getId(), "OWNER")).isEqualTo(1);
		User staff = userRepository.saveAndFlush(
				new User(uniqueId + "-staff@example.test", "test-hash", "Test Staff"));
		farmMemberService.addMember(user.getId(), farm.getId(), staff.getId(), "STAFF");
		assertThat(farmMemberRepository.existsByFarm_IdAndUser_Id(farm.getId(), staff.getId())).isTrue();
		farmMemberService.removeMember(user.getId(), farm.getId(), staff.getId());
		assertThat(farmMemberRepository.existsByFarm_IdAndUser_Id(farm.getId(), staff.getId())).isFalse();
		assertThat(animalRepository.findAllByFarm_Id(farm.getId()))
				.extracting(Animal::getId)
				.contains(animal.getId());
		assertThat(animalRepository.existsByFarm_IdAndTagIdentifier(farm.getId(), animal.getTagIdentifier()))
				.isTrue();
		assertThat(collarRepository.findAllByAnimal_Id(animal.getId()))
				.extracting(Collar::getId)
				.contains(collar.getId());
		assertThat(collarRepository.findByIdAndFarm_IdForUpdate(collar.getId(), farm.getId()))
				.contains(collar);
		assertThat(collarRepository.existsByDeviceIdentifier(collar.getDeviceIdentifier())).isTrue();
		assertThat(sensorRepository.findAllByCollar_Id(collar.getId()))
				.extracting(Sensor::getId)
				.contains(sensor.getId());
		assertThat(sensorRepository.findAllByFarm_IdAndCollar_Id(farm.getId(), collar.getId()))
				.extracting(Sensor::getId)
				.contains(sensor.getId());

		Collar unassignedCollar = collarRepository.saveAndFlush(new Collar(farm, null, "PHYSICAL"));
		assertThat(unassignedCollar.getAnimal()).isNull();
	}
}
