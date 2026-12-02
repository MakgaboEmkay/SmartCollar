package za.co.smartcollar.api.telemetry;

import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.telemetry.dto.TelemetryAnimalAssignmentResponse;
import za.co.smartcollar.api.telemetry.dto.TelemetryReadingResponse;

@Service
public class TelemetryReadService {

	private final FarmAuthorizationService authorizationService;
	private final CollarRepository collarRepository;
	private final TelemetryReadingRepository readingRepository;
	private final CollarAnimalAssignmentRepository assignmentRepository;

	public TelemetryReadService(
			FarmAuthorizationService authorizationService,
			CollarRepository collarRepository,
			TelemetryReadingRepository readingRepository,
			CollarAnimalAssignmentRepository assignmentRepository) {
		this.authorizationService = authorizationService;
		this.collarRepository = collarRepository;
		this.readingRepository = readingRepository;
		this.assignmentRepository = assignmentRepository;
	}

	@Transactional(readOnly = true)
	public TelemetryReadingResponse latest(Long userId, Long farmId, Long collarId) {
		authorizeAndRequireCollar(userId, farmId, collarId);
		TelemetryReading reading = readingRepository
				.findFirstByFarmIdAndCollarIdOrderByMeasuredAtDescReadingIdDesc(farmId, collarId)
				.orElseThrow(() -> new ResourceNotFoundException("Telemetry reading not found"));
		Map<Long, CollarAnimalAssignment> assignments = loadAssignments(
				List.of(reading), farmId, collarId);
		return toResponse(reading, assignments);
	}

	@Transactional(readOnly = true)
	public PageResponse<TelemetryReadingResponse> history(
			Long userId,
			Long farmId,
			Long collarId,
			String from,
			String to,
			int page,
			int size) {
		authorizeAndRequireCollar(userId, farmId, collarId);
		Instant fromTime = parseTimestamp(from, "from");
		Instant toTime = parseTimestamp(to, "to");
		if (fromTime != null && toTime != null && fromTime.isAfter(toTime)) {
			throw new IllegalArgumentException("from must not be after to");
		}
		Pageable pageable = pageRequest(page, size);
		Page<TelemetryReading> readings = readingRepository.findHistory(
				farmId, collarId, fromTime, toTime, pageable);
		Map<Long, CollarAnimalAssignment> assignments = loadAssignments(
				readings.getContent(), farmId, collarId);
		return PageResponse.from(readings, reading -> toResponse(reading, assignments));
	}

	private void authorizeAndRequireCollar(Long userId, Long farmId, Long collarId) {
		authorizationService.requireAccess(userId, farmId);
		collarRepository.findByIdAndFarm_Id(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
	}

	private Instant parseTimestamp(String value, String parameterName) {
		if (value == null) {
			return null;
		}
		try {
			return Instant.parse(value);
		} catch (DateTimeParseException exception) {
			throw new IllegalArgumentException(parameterName + " must be an ISO-8601 timestamp");
		}
	}

	private Pageable pageRequest(int page, int size) {
		if (page < 0 || size < 1 || size > Pagination.MAX_SIZE) {
			throw new IllegalArgumentException(
					"Page must be non-negative and size must be between 1 and " + Pagination.MAX_SIZE);
		}
		return PageRequest.of(
				page,
				size,
				Sort.by(Sort.Order.desc("measuredAt"), Sort.Order.desc("readingId")));
	}

	private Map<Long, CollarAnimalAssignment> loadAssignments(
			Collection<TelemetryReading> readings, Long farmId, Long collarId) {
		List<Long> assignmentIds = readings.stream()
				.map(TelemetryReading::getAssignmentId)
				.filter(id -> id != null)
				.distinct()
				.toList();
		if (assignmentIds.isEmpty()) {
			return Map.of();
		}
		return assignmentRepository.findAllByAssignmentIdInAndCollarIdAndFarmId(
						assignmentIds, collarId, farmId).stream()
				.collect(Collectors.toMap(CollarAnimalAssignment::getAssignmentId, Function.identity()));
	}

	private TelemetryReadingResponse toResponse(
			TelemetryReading reading, Map<Long, CollarAnimalAssignment> assignments) {
		CollarAnimalAssignment assignment = reading.getAssignmentId() == null
				? null
				: assignments.get(reading.getAssignmentId());
		TelemetryAnimalAssignmentResponse assignmentResponse = assignment == null
				? null
				: new TelemetryAnimalAssignmentResponse(
						assignment.getAssignmentId(),
						assignment.getAnimalId(),
						assignment.getStartedAt(),
						assignment.getEndedAt());
		return new TelemetryReadingResponse(
				reading.getEventUuid(),
				reading.getMeasuredAt(),
				reading.getReceivedAt(),
				assignmentResponse,
				reading.getGpsLatitude(),
				reading.getGpsLongitude(),
				reading.getGpsFixStatus(),
				reading.getActivityPercent(),
				reading.getMovementState(),
				reading.getTemperatureC(),
				reading.getBatteryPercent(),
				reading.getBatteryCondition(),
				reading.getLoraCommunicationStatus(),
				reading.getLoraRssiDbm(),
				reading.getEsp32Status(),
				reading.getDataOrigin(),
				reading.getSchemaVersion());
	}
}
