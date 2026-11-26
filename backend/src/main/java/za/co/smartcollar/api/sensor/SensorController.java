package za.co.smartcollar.api.sensor;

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
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.Sensor;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.sensor.dto.SensorCreateRequest;
import za.co.smartcollar.api.sensor.dto.SensorResponse;
import za.co.smartcollar.api.sensor.dto.SensorUpdateRequest;
import za.co.smartcollar.api.service.SensorService;

@RestController
@RequestMapping("/api/farms/{farmId}")
public class SensorController {

	private final SensorService sensorService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SensorController(SensorService sensorService, AuthenticatedUserIdService authenticatedUserIdService) {
		this.sensorService = sensorService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/sensors")
	public PageResponse<SensorResponse> findSensors(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Page<Sensor> sensors = sensorService.findSensors(userId, farmId, Pagination.byId(page, size));
		return PageResponse.from(sensors, sensor -> SensorResponse.from(farmId, sensor));
	}

	@GetMapping("/collars/{collarId}/sensors")
	public PageResponse<SensorResponse> findSensorsForCollar(
			@PathVariable Long farmId,
			@PathVariable Long collarId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Page<Sensor> sensors = sensorService.findSensorsForCollar(
				userId, farmId, collarId, Pagination.byId(page, size));
		return PageResponse.from(sensors, sensor -> SensorResponse.from(farmId, sensor));
	}

	@PostMapping("/collars/{collarId}/sensors")
	public ResponseEntity<SensorResponse> createSensor(
			@PathVariable Long farmId,
			@PathVariable Long collarId,
			@Valid @RequestBody SensorCreateRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Sensor sensor = sensorService.createSensor(
				userId, farmId, collarId, request.sensorKey(), request.sensorType(), request.unit());
		return ResponseEntity.created(URI.create(
				"/api/farms/" + farmId + "/sensors/" + sensor.getId()))
				.body(SensorResponse.from(farmId, sensor));
	}

	@GetMapping("/sensors/{sensorId}")
	public SensorResponse getSensor(@PathVariable Long farmId, @PathVariable Long sensorId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return SensorResponse.from(farmId, sensorService.getSensor(userId, farmId, sensorId));
	}

	@PutMapping("/sensors/{sensorId}")
	public SensorResponse updateSensor(
			@PathVariable Long farmId,
			@PathVariable Long sensorId,
			@Valid @RequestBody SensorUpdateRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Sensor sensor = sensorService.updateSensor(
				userId,
				farmId,
				sensorId,
				request.collarId(),
				request.sensorKey(),
				request.sensorType(),
				request.unit(),
				request.enabled());
		return SensorResponse.from(farmId, sensor);
	}

	@DeleteMapping("/sensors/{sensorId}")
	public ResponseEntity<Void> deleteSensor(@PathVariable Long farmId, @PathVariable Long sensorId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		sensorService.deleteSensor(userId, farmId, sensorId);
		return ResponseEntity.noContent().build();
	}
}
