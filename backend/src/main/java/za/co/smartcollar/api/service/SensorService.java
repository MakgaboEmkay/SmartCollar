package za.co.smartcollar.api.service;

import java.util.List;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.Sensor;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.SensorRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class SensorService {

	private static final Set<FarmRole> WRITERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF);

	private final FarmAuthorizationService authorizationService;
	private final CollarRepository collarRepository;
	private final SensorRepository sensorRepository;

	public SensorService(
			FarmAuthorizationService authorizationService,
			CollarRepository collarRepository,
			SensorRepository sensorRepository) {
		this.authorizationService = authorizationService;
		this.collarRepository = collarRepository;
		this.sensorRepository = sensorRepository;
	}

	@Transactional
	public Sensor createSensor(
			Long userId, Long farmId, Long collarId, String sensorKey, String sensorType, String unit) {
		Farm farm = authorizationService.requireRole(userId, farmId, WRITERS);
		validateRequiredText(sensorKey, "Sensor key");
		validateRequiredText(sensorType, "Sensor type");
		Collar collar = findCollarForUpdate(collarId, farmId);
		ensureSensorKeyAvailable(farmId, collarId, sensorKey, null);
		Sensor sensor = new Sensor(farm, collar, sensorKey, sensorType);
		sensor.setUnit(unit);
		return sensorRepository.save(sensor);
	}

	@Transactional(readOnly = true)
	public List<Sensor> findSensorsForCollar(Long userId, Long farmId, Long collarId) {
		authorizationService.requireAccess(userId, farmId);
		findCollarInFarm(collarId, farmId);
		return sensorRepository.findAllByFarm_IdAndCollar_Id(farmId, collarId);
	}

	@Transactional(readOnly = true)
	public Page<Sensor> findSensors(Long userId, Long farmId, Pageable pageable) {
		authorizationService.requireAccess(userId, farmId);
		return sensorRepository.findAllByFarm_Id(farmId, pageable);
	}

	@Transactional(readOnly = true)
	public Page<Sensor> findSensorsForCollar(Long userId, Long farmId, Long collarId, Pageable pageable) {
		authorizationService.requireAccess(userId, farmId);
		findCollarInFarm(collarId, farmId);
		return sensorRepository.findAllByFarm_IdAndCollar_Id(farmId, collarId, pageable);
	}

	@Transactional(readOnly = true)
	public Sensor getSensor(Long userId, Long farmId, Long sensorId) {
		authorizationService.requireAccess(userId, farmId);
		return findSensorInFarm(sensorId, farmId);
	}

	@Transactional
	public Sensor updateSensor(
			Long userId,
			Long farmId,
			Long sensorId,
			Long collarId,
			String sensorKey,
			String sensorType,
			String unit,
			boolean enabled) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		Sensor sensor = findSensorInFarm(sensorId, farmId);
		validateRequiredText(sensorKey, "Sensor key");
		validateRequiredText(sensorType, "Sensor type");
		Collar collar = findCollarForUpdate(collarId, farmId);
		ensureSensorKeyAvailable(farmId, collarId, sensorKey, sensorId);
		sensor.setCollar(collar);
		sensor.setSensorKey(sensorKey);
		sensor.setSensorType(sensorType);
		sensor.setUnit(unit);
		sensor.setEnabled(enabled);
		return sensorRepository.save(sensor);
	}

	@Transactional
	public void deleteSensor(Long userId, Long farmId, Long sensorId) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		sensorRepository.delete(findSensorInFarm(sensorId, farmId));
	}

	private Collar findCollarInFarm(Long collarId, Long farmId) {
		return collarRepository.findByIdAndFarm_Id(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
	}

	private Collar findCollarForUpdate(Long collarId, Long farmId) {
		return collarRepository.findByIdAndFarm_IdForUpdate(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
	}

	private Sensor findSensorInFarm(Long sensorId, Long farmId) {
		return sensorRepository.findByIdAndFarm_Id(sensorId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Sensor not found in this farm"));
	}

	private void ensureSensorKeyAvailable(Long farmId, Long collarId, String sensorKey, Long sensorId) {
		boolean duplicate = sensorId == null
				? sensorRepository.existsByFarm_IdAndCollar_IdAndSensorKey(farmId, collarId, sensorKey)
				: sensorRepository.existsByFarm_IdAndCollar_IdAndSensorKeyAndIdNot(
						farmId, collarId, sensorKey, sensorId);
		if (duplicate) {
			throw new ResourceConflictException("Sensor key is already in use for this collar");
		}
	}

	private void validateRequiredText(String value, String fieldName) {
		if (!StringUtils.hasText(value)) {
			throw new IllegalArgumentException(fieldName + " must not be blank");
		}
	}
}
