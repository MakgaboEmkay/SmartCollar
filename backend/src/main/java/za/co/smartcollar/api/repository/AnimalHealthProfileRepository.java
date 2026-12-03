package za.co.smartcollar.api.repository;

import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.AnimalHealthProfile;

public interface AnimalHealthProfileRepository extends JpaRepository<AnimalHealthProfile, Long> {

	Optional<AnimalHealthProfile> findByFarmIdAndAnimalId(Long farmId, Long animalId);
}
