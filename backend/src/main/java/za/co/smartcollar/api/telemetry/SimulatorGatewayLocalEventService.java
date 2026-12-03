package za.co.smartcollar.api.telemetry;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.SimulatedGateway;
import za.co.smartcollar.api.entity.SimulatedGatewayLocalEvent;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayCollarAssignmentRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayLocalEventRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.telemetry.dto.SimulatorGatewayLocalEventBatchRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatorGatewayLocalEventBatchResponse;
import za.co.smartcollar.api.telemetry.dto.SimulatorGatewayLocalEventRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatorGatewayLocalEventResult;

@Service
public class SimulatorGatewayLocalEventService {

	private static final Instant MIN_MYSQL_TIMESTAMP = Instant.parse("1970-01-01T00:00:01Z");
	private static final Instant MAX_MYSQL_TIMESTAMP = Instant.parse("2038-01-19T03:14:07.999999Z");

	private final CollarRepository collarRepository;
	private final SimulatedGatewayRepository gatewayRepository;
	private final SimulatedGatewayCollarAssignmentRepository assignmentRepository;
	private final SimulatedGatewayLocalEventRepository eventRepository;

	public SimulatorGatewayLocalEventService(
			CollarRepository collarRepository,
			SimulatedGatewayRepository gatewayRepository,
			SimulatedGatewayCollarAssignmentRepository assignmentRepository,
			SimulatedGatewayLocalEventRepository eventRepository) {
		this.collarRepository = collarRepository;
		this.gatewayRepository = gatewayRepository;
		this.assignmentRepository = assignmentRepository;
		this.eventRepository = eventRepository;
	}

	@Transactional
	public SimulatorGatewayLocalEventBatchResponse record(
			DevicePrincipal principal, SimulatorGatewayLocalEventBatchRequest request) {
		if (principal == null || request == null || request.events() == null ||
				request.events().isEmpty() || request.events().size() > 100) {
			throw new IllegalArgumentException("A device-authenticated local event batch is required");
		}
		String gatewayId = canonicalUuid(request.gatewayId());
		Collar collar = collarRepository
				.findByIdAndFarm_IdForUpdate(principal.collarId(), principal.farmId())
				.orElseThrow(() -> new ResourceNotFoundException("Simulator collar not found"));
		if (!collar.isActive() || !"SIMULATED".equals(collar.getCollarType())) {
			throw new ResourceConflictException("Local events are only accepted for active simulated collars");
		}
		SimulatedGateway gateway = gatewayRepository
				.findByGatewayIdAndFarmId(gatewayId, principal.farmId())
				.filter(SimulatedGateway::isActive)
				.orElseThrow(() -> new ResourceNotFoundException("Gateway not found in this farm"));
		assignmentRepository.findByGatewayIdAndFarmIdAndCollarId(
						gateway.getGatewayId(), principal.farmId(), collar.getId())
				.orElseThrow(() -> new ResourceConflictException(
						"Device credential is not assigned to this simulated gateway"));

		Set<String> requestIds = new HashSet<>();
		List<SimulatorGatewayLocalEventResult> results = new ArrayList<>();
		int accepted = 0;
		int duplicate = 0;
		int rejected = 0;
		for (SimulatorGatewayLocalEventRequest event : request.events()) {
			if (!"SIMULATOR_TEST_ONLY".equals(event.eventType())) {
				throw new IllegalArgumentException("Only test-only simulator events are accepted");
			}
			String eventUuid = canonicalUuid(event.eventUuid());
			if (!requestIds.add(eventUuid)) {
				results.add(result(eventUuid, "DUPLICATE"));
				duplicate++;
				continue;
			}
			validateTimestamp(event.occurredAt());
			SimulatedGatewayLocalEvent existing = eventRepository.findById(eventUuid).orElse(null);
			if (existing != null) {
				if (existing.getGatewayId().equals(gatewayId) &&
						existing.getFarmId().equals(principal.farmId()) &&
						existing.getCollarId().equals(collar.getId())) {
					results.add(result(eventUuid, "DUPLICATE"));
					duplicate++;
				} else {
					results.add(result(eventUuid, "REJECTED"));
					rejected++;
				}
				continue;
			}

			eventRepository.saveAndFlush(new SimulatedGatewayLocalEvent(
					eventUuid,
					gatewayId,
					principal.farmId(),
					collar.getId(),
					event.occurredAt().truncatedTo(ChronoUnit.MICROS)));
			results.add(result(eventUuid, "ACCEPTED"));
			accepted++;
		}
		return new SimulatorGatewayLocalEventBatchResponse(
				accepted, duplicate, rejected, List.copyOf(results));
	}

	private SimulatorGatewayLocalEventResult result(String eventUuid, String status) {
		return new SimulatorGatewayLocalEventResult(
				eventUuid, status, "SIMULATOR_LOCAL", "TEST_ONLY");
	}

	private static void validateTimestamp(Instant timestamp) {
		if (timestamp == null ||
				timestamp.isBefore(MIN_MYSQL_TIMESTAMP) ||
				timestamp.isAfter(MAX_MYSQL_TIMESTAMP)) {
			throw new IllegalArgumentException(
					"Local event timestamps are outside the supported database range");
		}
	}

	private static String canonicalUuid(String value) {
		if (value == null || value.isBlank()) {
			throw new IllegalArgumentException("A valid UUID is required");
		}
		try {
			String canonical = UUID.fromString(value).toString();
			if (!canonical.equalsIgnoreCase(value)) {
				throw new IllegalArgumentException("A canonical UUID is required");
			}
			return canonical;
		} catch (IllegalArgumentException exception) {
			throw new IllegalArgumentException("A valid UUID is required");
		}
	}
}
