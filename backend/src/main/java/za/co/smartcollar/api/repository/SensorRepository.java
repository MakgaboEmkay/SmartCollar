package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.Sensor;

public interface SensorRepository extends JpaRepository<Sensor, Long> {

	List<Sensor> findAllByCollar_Id(Long collarId);

	List<Sensor> findAllByFarm_IdAndCollar_Id(Long farmId, Long collarId);

	Page<Sensor> findAllByFarm_Id(Long farmId, Pageable pageable);

	Page<Sensor> findAllByFarm_IdAndCollar_Id(Long farmId, Long collarId, Pageable pageable);

	Optional<Sensor> findByIdAndFarm_Id(Long id, Long farmId);

	boolean existsByCollar_IdAndFarm_Id(Long collarId, Long farmId);

	boolean existsByFarm_IdAndCollar_IdAndSensorKey(Long farmId, Long collarId, String sensorKey);

	boolean existsByFarm_IdAndCollar_IdAndSensorKeyAndIdNot(
			Long farmId, Long collarId, String sensorKey, Long id);
}
