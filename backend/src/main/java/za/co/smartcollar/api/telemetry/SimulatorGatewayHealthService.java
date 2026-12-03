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
import za.co.smartcollar.api.entity.SimulatedGatewayCollarAssignment;
import za.co.smartcollar.api.entity.SimulatedGatewayHealth;
import za.co.smartcollar.api.entity.SimulatedGatewayRejectedReading;
import za.co.smartcollar.api.entity.SimulatedGatewayRetryCommand;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayCollarAssignmentRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayHealthRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayRejectedReadingRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayRetryCommandRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.FarmRole;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.telemetry.dto.SimulatedGatewayCreateRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatedGatewayRegistrationResponse;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthRequest;
import za.co.smartcollar.api.telemetry.dto.SimulatorHealthResponse;
import za.co.smartcollar.api.telemetry.dto.SimulatorRejectedReadingReport;
import za.co.smartcollar.api.telemetry.dto.SimulatorRejectedReadingResponse;
import za.co.smartcollar.api.telemetry.dto.SimulatorRetryCommandResponse;

@Service
public class SimulatorGatewayHealthService {

	private static final String SIMULATED_MODE = "UNITY_SIMULATED";
	private static final String ACTIVE_RETRY_COMMAND = "PENDING";
	private static final Set<FarmRole> GATEWAY_MANAGERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN);
	private static final Instant MIN_MYSQL_TIMESTAMP = Instant.parse("1970-01-01T00:00:01Z");
	private static final Instant MAX_MYSQL_TIMESTAMP = Instant.parse("2038-01-19T03:14:07.999999Z");
	private static final long CONNECTED_WINDOW_SECONDS = 120;
	private static final int MAX_VISIBLE_REJECTIONS = 100;

	private final CollarRepository collarRepository;
	private final SimulatedGatewayHealthRepository healthRepository;
	private final SimulatedGatewayRepository gatewayRepository;
	private final SimulatedGatewayCollarAssignmentRepository assignmentRepository;
	private final SimulatedGatewayRejectedReadingRepository rejectedReadingRepository;
	private final SimulatedGatewayRetryCommandRepository retryCommandRepository;
	private final FarmAuthorizationService authorizationService;

	public SimulatorGatewayHealthService(
			CollarRepository collarRepository,
			SimulatedGatewayHealthRepository healthRepository,
			SimulatedGatewayRepository gatewayRepository,
			SimulatedGatewayCollarAssignmentRepository assignmentRepository,
			SimulatedGatewayRejectedReadingRepository rejectedReadingRepository,
			SimulatedGatewayRetryCommandRepository retryCommandRepository,
			FarmAuthorizationService authorizationService) {
		this.collarRepository = collarRepository;
		this.healthRepository = healthRepository;
		this.gatewayRepository = gatewayRepository;
		this.assignmentRepository = assignmentRepository;
		this.rejectedReadingRepository = rejectedReadingRepository;
		this.retryCommandRepository = retryCommandRepository;
		this.authorizationService = authorizationService;
	}

	@Transactional
	public SimulatedGatewayRegistrationResponse register(
			Long userId, Long farmId, SimulatedGatewayCreateRequest request) {
		authorizationService.requireRole(userId, farmId, GATEWAY_MANAGERS);
		if (request == null || request.collarIds() == null ||
				request.collarIds().isEmpty() || request.collarIds().size() > 100) {
			throw new IllegalArgumentException("Between one and 100 simulated collars are required");
		}
		if (request.name() == null || request.name().isBlank() || request.name().length() > 120) {
			throw new IllegalArgumentException("A gateway name between one and 120 characters is required");
		}
		if (request.collarIds().stream().anyMatch(id -> id == null || id <= 0) ||
				new HashSet<>(request.collarIds()).size() != request.collarIds().size()) {
			throw new IllegalArgumentException("Gateway collar IDs must be positive and unique");
		}

		List<Collar> collars = collarRepository.findAllByFarm_IdAndIdIn(farmId, request.collarIds());
		if (collars.size() != request.collarIds().size()) {
			throw new ResourceNotFoundException("One or more collars were not found in this farm");
		}
		for (Collar collar : collars) {
			if (!collar.isActive() || !"SIMULATED".equals(collar.getCollarType())) {
				throw new ResourceConflictException(
						"Only active simulated collars can be assigned to a software gateway");
			}
			if (assignmentRepository.findByFarmIdAndCollarId(farmId, collar.getId()).isPresent()) {
				throw new ResourceConflictException("A simulated collar is already assigned to a gateway");
			}
		}

		String gatewayId = UUID.randomUUID().toString();
		SimulatedGateway gateway = gatewayRepository.saveAndFlush(new SimulatedGateway(
				gatewayId, farmId, request.name().trim(), userId));
		List<SimulatedGatewayCollarAssignment> assignments = collars.stream()
				.map(collar -> new SimulatedGatewayCollarAssignment(
						gatewayId, farmId, collar.getId()))
				.toList();
		assignmentRepository.saveAllAndFlush(assignments);

		return new SimulatedGatewayRegistrationResponse(
				gateway.getGatewayId(),
				gateway.getFarmId(),
				gateway.getName(),
				"SOFTWARE_SIMULATED",
				assignments.stream().map(SimulatedGatewayCollarAssignment::getCollarId).toList(),
				gateway.getCreatedAt() == null ? Instant.now() : gateway.getCreatedAt());
	}

	@Transactional
	public SimulatorHealthResponse report(DevicePrincipal principal, SimulatorHealthRequest request) {
		if (principal == null || request == null) {
			throw new IllegalArgumentException("Authenticated simulator health data is required");
		}
		if (request.queuedTelemetryCount() == null || request.rejectedTelemetryCount() == null) {
			throw new IllegalArgumentException("Simulator queue counts are required");
		}
		if (request.rejectedTelemetryCount() > request.queuedTelemetryCount()) {
			throw new IllegalArgumentException("Rejected telemetry cannot exceed the queued telemetry count");
		}
		if (request.queuedTelemetryCount() == 0 && request.oldestPendingAt() != null) {
			throw new IllegalArgumentException("Oldest pending time requires a non-empty telemetry queue");
		}
		validateTimestamp(request.oldestPendingAt());
		validateTimestamp(request.lastSuccessfulSyncAt());
		validateNonNegative(request.localEventCount(), "Local event count");
		validateNonNegative(request.synchronizationFailureCount(), "Synchronization failure count");

		Collar collar = collarRepository
				.findByIdAndFarm_IdForUpdate(principal.collarId(), principal.farmId())
				.orElseThrow(() -> new ResourceNotFoundException("Simulator collar not found"));
		if (!collar.isActive()) {
			throw new ResourceConflictException("Health cannot be reported for an inactive collar");
		}
		if (!"SIMULATED".equals(collar.getCollarType())) {
			throw new ResourceConflictException("Simulator health is only available for simulated collars");
		}

		SimulatedGatewayCollarAssignment assignment = assignmentRepository
				.findByFarmIdAndCollarId(principal.farmId(), principal.collarId())
				.orElse(null);
		String gatewayId = request.gatewayId();
		if (assignment != null) {
			if (gatewayId != null && !canonicalUuid(gatewayId).equals(assignment.getGatewayId())) {
				throw new ResourceConflictException(
						"Device credential is not assigned to the reported simulated gateway");
			}
			gatewayId = assignment.getGatewayId();
			requireGatewayAssignment(gatewayId, principal.farmId(), principal.collarId());
		} else if (gatewayId != null) {
			throw new ResourceConflictException(
					"Device credential is not assigned to the reported simulated gateway");
		} else if (request.localEventCount() != null && request.localEventCount() > 0) {
			throw new IllegalArgumentException("Local events require a registered simulated gateway");
		}
		final String assignedGatewayId = gatewayId;

		Instant reportedAt = Instant.now().truncatedTo(ChronoUnit.MICROS);
		List<SimulatorRejectedReadingReport> rejectedReports =
				request.rejectedReadings() == null ? List.of() : request.rejectedReadings();
		validateRejectedReports(request, rejectedReports);
		List<String> appliedCommandIds = request.appliedRetryCommandIds() == null
				? List.of()
				: request.appliedRetryCommandIds();
		applyRetryAcknowledgements(
				assignedGatewayId, principal.collarId(), appliedCommandIds, reportedAt);
		reportRejectedReadings(
				assignedGatewayId,
				principal.farmId(),
				principal.collarId(),
				rejectedReports,
				Boolean.TRUE.equals(request.rejectedReadingsComplete()),
				reportedAt);

		Instant oldestPendingAt = truncateToDatabasePrecision(request.oldestPendingAt());
		Instant lastSuccessfulSyncAt = truncateToDatabasePrecision(request.lastSuccessfulSyncAt());
		int localEventCount = request.localEventCount() == null ? 0 : request.localEventCount();
		int synchronizationFailureCount =
				request.synchronizationFailureCount() == null
						? 0
						: request.synchronizationFailureCount();
		SimulatedGatewayHealth health = healthRepository.findById(collar.getId())
				.orElseGet(() -> new SimulatedGatewayHealth(
						collar.getId(),
						principal.farmId(),
						reportedAt,
						request.queuedTelemetryCount(),
						request.rejectedTelemetryCount(),
						oldestPendingAt,
						lastSuccessfulSyncAt,
						assignedGatewayId,
						localEventCount,
						synchronizationFailureCount));
		health.report(
				reportedAt,
				request.queuedTelemetryCount(),
				request.rejectedTelemetryCount(),
				oldestPendingAt,
				lastSuccessfulSyncAt,
				assignedGatewayId,
				localEventCount,
				synchronizationFailureCount);
		healthRepository.saveAndFlush(health);

		List<SimulatorRetryCommandResponse> pendingCommands = assignedGatewayId == null
				? List.of()
				: retryCommandRepository
						.findAllByGatewayIdAndCollarIdAndStatusOrderByRequestedAtAsc(
								assignedGatewayId, collar.getId(), ACTIVE_RETRY_COMMAND)
						.stream()
						.map(this::toRetryCommandResponse)
						.toList();
		return toResponse(collar.getId(), principal.farmId(), health, pendingCommands);
	}

	@Transactional(readOnly = true)
	public SimulatorHealthResponse get(Long userId, Long farmId, Long collarId) {
		authorizationService.requireAccess(userId, farmId);
		FarmMember membership = authorizationService.requireMembership(userId, farmId);
		boolean canRetry = FarmRole.fromStoredValue(membership.getRole())
				.filter(GATEWAY_MANAGERS::contains)
				.isPresent();
		Collar collar = collarRepository.findByIdAndFarm_Id(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
		if (!"SIMULATED".equals(collar.getCollarType())) {
			throw new ResourceNotFoundException("Simulator health has not been reported");
		}

		SimulatedGatewayHealth health = healthRepository.findById(collarId)
				.filter(item -> item.getFarmId().equals(farmId))
				.orElse(null);
		SimulatedGatewayCollarAssignment assignment =
				assignmentRepository.findByFarmIdAndCollarId(farmId, collarId).orElse(null);
		String gatewayId = assignment == null
				? (health == null ? null : health.getGatewayId())
				: assignment.getGatewayId();
		if (health == null && gatewayId == null) {
			throw new ResourceNotFoundException("Simulator health has not been reported");
		}

		SimulatedGateway gateway = gatewayId == null
				? null
				: gatewayRepository.findByGatewayIdAndFarmId(gatewayId, farmId)
						.orElseThrow(() -> new ResourceNotFoundException("Gateway not found in this farm"));
		List<SimulatedGatewayHealth> gatewayHealth = gatewayId == null
				? (health == null ? List.of() : List.of(health))
				: healthRepository.findAllByGatewayIdAndFarmId(gatewayId, farmId);
		if (health != null && gatewayHealth.stream()
				.noneMatch(item -> item.getCollarId().equals(health.getCollarId()))) {
			gatewayHealth = new ArrayList<>(gatewayHealth);
			gatewayHealth.add(health);
		}
		return aggregateResponse(
				collarId, farmId, health, gateway, gatewayHealth, List.of(), canRetry);
	}

	@Transactional(readOnly = true)
	public List<SimulatedGatewayRegistrationResponse> list(Long userId, Long farmId) {
		authorizationService.requireAccess(userId, farmId);
		return gatewayRepository.findAllByFarmIdAndActiveTrueOrderByCreatedAtDesc(farmId)
				.stream()
				.map(gateway -> new SimulatedGatewayRegistrationResponse(
						gateway.getGatewayId(),
						gateway.getFarmId(),
						gateway.getName(),
						"SOFTWARE_SIMULATED",
						assignmentRepository
								.findAllByGatewayIdAndFarmIdOrderByAssignedAtAsc(
										gateway.getGatewayId(), farmId)
								.stream()
								.map(SimulatedGatewayCollarAssignment::getCollarId)
								.toList(),
						gateway.getCreatedAt()))
				.toList();
	}

	@Transactional
	public SimulatorRetryCommandResponse requestRetry(
			Long userId, Long farmId, String gatewayId, Long collarId, String eventUuid) {
		authorizationService.requireRole(userId, farmId, GATEWAY_MANAGERS);
		Collar collar = collarRepository.findByIdAndFarm_IdForUpdate(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
		if (!collar.isActive() || !"SIMULATED".equals(collar.getCollarType())) {
			throw new ResourceConflictException(
					"Retry requests require an active simulated collar");
		}
		requireGatewayAssignment(gatewayId, farmId, collarId);
		String canonicalEventUuid = canonicalUuid(eventUuid);
		SimulatedGatewayRejectedReading rejected = rejectedReadingRepository
				.findByGatewayIdAndCollarIdAndEventUuidForUpdate(
						gatewayId, collarId, canonicalEventUuid)
				.filter(item -> item.getFarmId().equals(farmId))
				.orElseThrow(() -> new ResourceNotFoundException(
						"Rejected telemetry was not found for this gateway and collar"));

		if ("RETRY_REQUESTED".equals(rejected.getStatus())) {
			return retryCommandRepository
					.findFirstByGatewayIdAndCollarIdAndEventUuidAndStatusOrderByRequestedAtDesc(
							gatewayId, collarId, canonicalEventUuid, ACTIVE_RETRY_COMMAND)
					.map(this::toRetryCommandResponse)
					.orElseThrow(() -> new ResourceConflictException(
							"A retry is already requested for this event"));
		}
		if (!"REJECTED".equals(rejected.getStatus())) {
			throw new ResourceConflictException("This event is not currently eligible for retry");
		}

		rejected.requestRetry();
		rejectedReadingRepository.save(rejected);
		SimulatedGatewayRetryCommand command = retryCommandRepository.saveAndFlush(
				new SimulatedGatewayRetryCommand(
						UUID.randomUUID().toString(),
						gatewayId,
						farmId,
						collarId,
						canonicalEventUuid,
						userId));
		return toRetryCommandResponse(command);
	}

	private SimulatorHealthResponse toResponse(
			Long collarId,
			Long farmId,
			SimulatedGatewayHealth health,
			List<SimulatorRetryCommandResponse> pendingCommands) {
		SimulatedGateway gateway = health.getGatewayId() == null
				? null
				: gatewayRepository.findByGatewayIdAndFarmId(health.getGatewayId(), farmId)
						.orElse(null);
		List<SimulatedGatewayHealth> gatewayHealth = health.getGatewayId() == null
				? List.of(health)
				: healthRepository.findAllByGatewayIdAndFarmId(health.getGatewayId(), farmId);
		return aggregateResponse(
				collarId, farmId, health, gateway, gatewayHealth, pendingCommands, false);
	}

	private SimulatorHealthResponse aggregateResponse(
			Long collarId,
			Long farmId,
			SimulatedGatewayHealth selectedHealth,
			SimulatedGateway gateway,
			List<SimulatedGatewayHealth> gatewayHealth,
			List<SimulatorRetryCommandResponse> pendingCommands,
			boolean canRetryRejectedReadings) {
		Instant now = Instant.now();
		int pendingCount = gatewayHealth.stream()
				.mapToInt(SimulatedGatewayHealth::getQueuedTelemetryCount)
				.sum();
		int rejectedCount = gatewayHealth.stream()
				.mapToInt(SimulatedGatewayHealth::getRejectedTelemetryCount)
				.sum();
		int localEventCount = gatewayHealth.stream()
				.mapToInt(SimulatedGatewayHealth::getLocalEventCount)
				.sum();
		int synchronizationFailures = gatewayHealth.stream()
				.mapToInt(SimulatedGatewayHealth::getSynchronizationFailureCount)
				.sum();
		Instant oldestPending = gatewayHealth.stream()
				.map(SimulatedGatewayHealth::getOldestPendingAt)
				.filter(value -> value != null)
				.min(Instant::compareTo)
				.orElse(null);
		Instant lastSuccessfulSync = gatewayHealth.stream()
				.map(SimulatedGatewayHealth::getLastSuccessfulSyncAt)
				.filter(value -> value != null)
				.max(Instant::compareTo)
				.orElse(null);
		long connectedCollars = gateway == null
				? (selectedHealth != null &&
						selectedHealth.getLastReportedAt().isAfter(now.minusSeconds(CONNECTED_WINDOW_SECONDS))
						? 1
						: 0)
				: healthRepository.countByGatewayIdAndFarmIdAndLastReportedAtAfter(
						gateway.getGatewayId(), farmId, now.minusSeconds(CONNECTED_WINDOW_SECONDS));
		String connectivity = connectedCollars > 0 ? "CONNECTED" : "UNKNOWN";
		List<SimulatorRejectedReadingResponse> rejected = gateway == null
				? List.of()
				: rejectedReadingRepository
						.findAllByGatewayIdAndFarmIdOrderByLastReportedAtDesc(
								gateway.getGatewayId(), farmId)
						.stream()
						.filter(item -> !"RESOLVED".equals(item.getStatus()))
						.limit(MAX_VISIBLE_REJECTIONS)
						.map(item -> new SimulatorRejectedReadingResponse(
								item.getCollarId(),
								item.getEventUuid(),
								item.getReasonCode(),
								item.getStatus(),
								item.getLastReportedAt()))
						.toList();

		return new SimulatorHealthResponse(
				collarId,
				farmId,
				SIMULATED_MODE,
				"SOFTWARE_SIMULATED",
				selectedHealth == null ? null : selectedHealth.getLastReportedAt(),
				selectedHealth == null ? 0 : selectedHealth.getQueuedTelemetryCount(),
				selectedHealth == null ? 0 : selectedHealth.getRejectedTelemetryCount(),
				selectedHealth == null ? null : selectedHealth.getOldestPendingAt(),
				selectedHealth == null ? null : selectedHealth.getLastSuccessfulSyncAt(),
				gateway == null ? null : gateway.getGatewayId(),
				gateway == null ? null : gateway.getName(),
				connectivity,
				(int) connectedCollars,
				pendingCount,
				rejectedCount,
				oldestPending,
				lastSuccessfulSync,
				localEventCount,
				synchronizationFailures,
				canRetryRejectedReadings,
				rejected,
				pendingCommands);
	}

	private void validateRejectedReports(
			SimulatorHealthRequest request, List<SimulatorRejectedReadingReport> reports) {
		if (request.gatewayId() == null && !reports.isEmpty()) {
			throw new IllegalArgumentException("Rejected reading details require a registered gateway");
		}
		Set<String> eventIds = new HashSet<>();
		for (SimulatorRejectedReadingReport report : reports) {
			String eventUuid = canonicalUuid(report.eventUuid());
			if (!eventIds.add(eventUuid)) {
				throw new IllegalArgumentException("Rejected reading event IDs must be unique");
			}
		}
		if (reports.size() > request.rejectedTelemetryCount()) {
			throw new IllegalArgumentException(
					"Reported rejected readings cannot exceed the rejected telemetry count");
		}
		if (Boolean.TRUE.equals(request.rejectedReadingsComplete()) &&
				reports.size() != request.rejectedTelemetryCount()) {
			throw new IllegalArgumentException(
					"A complete rejected-reading report must include every retained rejection");
		}
	}

	private void reportRejectedReadings(
			String gatewayId,
			Long farmId,
			Long collarId,
			List<SimulatorRejectedReadingReport> reports,
			boolean complete,
			Instant reportedAt) {
		if (gatewayId == null) {
			return;
		}
		Set<String> reportedIds = new HashSet<>();
		for (SimulatorRejectedReadingReport report : reports) {
			String eventUuid = canonicalUuid(report.eventUuid());
			reportedIds.add(eventUuid);
			SimulatedGatewayRejectedReading rejected = rejectedReadingRepository
					.findByGatewayIdAndCollarIdAndEventUuid(gatewayId, collarId, eventUuid)
					.orElseGet(() -> new SimulatedGatewayRejectedReading(
							gatewayId,
							farmId,
							collarId,
							eventUuid,
							report.reasonCode(),
							reportedAt));
			if (!rejected.getFarmId().equals(farmId)) {
				throw new ResourceConflictException("Rejected telemetry belongs to another farm");
			}
			rejected.report(report.reasonCode(), reportedAt);
			rejectedReadingRepository.save(rejected);
		}

		if (!complete) {
			return;
		}
		for (SimulatedGatewayRejectedReading rejected : rejectedReadingRepository
				.findAllByGatewayIdAndCollarIdAndStatusNot(gatewayId, collarId, "RESOLVED")) {
			if (reportedIds.contains(rejected.getEventUuid())) {
				continue;
			}
			if ("RETRY_REQUESTED".equals(rejected.getStatus())) {
				rejected.markRetrying();
				rejectedReadingRepository.save(rejected);
			} else if ("REJECTED".equals(rejected.getStatus())) {
				rejected.resolve();
				rejectedReadingRepository.save(rejected);
			}
		}
	}

	private void applyRetryAcknowledgements(
			String gatewayId, Long collarId, List<String> commandIds, Instant appliedAt) {
		if (!commandIds.isEmpty() && gatewayId == null) {
			throw new IllegalArgumentException("Retry acknowledgements require a registered gateway");
		}
		Set<String> uniqueIds = new HashSet<>();
		for (String commandId : commandIds) {
			String canonicalId = canonicalUuid(commandId);
			if (!uniqueIds.add(canonicalId)) {
				throw new IllegalArgumentException("Retry command IDs must be unique");
			}
			SimulatedGatewayRetryCommand command = retryCommandRepository.findById(canonicalId)
					.orElseThrow(() -> new ResourceNotFoundException("Retry command not found"));
			if (!command.getGatewayId().equals(gatewayId) ||
					!command.getCollarId().equals(collarId)) {
				throw new ResourceConflictException("Retry command is not active for this collar");
			}
			if ("APPLIED".equals(command.getStatus())) {
				continue;
			}
			if (!ACTIVE_RETRY_COMMAND.equals(command.getStatus())) {
				throw new ResourceConflictException("Retry command is not active for this collar");
			}
			command.markApplied(appliedAt);
			retryCommandRepository.save(command);
			rejectedReadingRepository
					.findByGatewayIdAndCollarIdAndEventUuid(
							gatewayId, collarId, command.getEventUuid())
					.ifPresent(SimulatedGatewayRejectedReading::markRetrying);
		}
	}

	private SimulatedGateway requireGatewayAssignment(
			String gatewayId, Long farmId, Long collarId) {
		String canonicalGatewayId = canonicalUuid(gatewayId);
		SimulatedGateway gateway = gatewayRepository
				.findByGatewayIdAndFarmId(canonicalGatewayId, farmId)
				.filter(SimulatedGateway::isActive)
				.orElseThrow(() -> new ResourceNotFoundException("Gateway not found in this farm"));
		assignmentRepository.findByGatewayIdAndFarmIdAndCollarId(
						canonicalGatewayId, farmId, collarId)
				.orElseThrow(() -> new ResourceConflictException(
						"Device credential is not assigned to this simulated gateway"));
		return gateway;
	}

	private SimulatorRetryCommandResponse toRetryCommandResponse(
			SimulatedGatewayRetryCommand command) {
		return new SimulatorRetryCommandResponse(
				command.getCommandId(),
				command.getEventUuid(),
				command.getStatus(),
				command.getRequestedAt());
	}

	private static void validateTimestamp(Instant timestamp) {
		if (timestamp != null &&
				(timestamp.isBefore(MIN_MYSQL_TIMESTAMP) || timestamp.isAfter(MAX_MYSQL_TIMESTAMP))) {
			throw new IllegalArgumentException("Simulator health timestamps are outside the supported range");
		}
	}

	private static void validateNonNegative(Integer value, String label) {
		if (value != null && value < 0) {
			throw new IllegalArgumentException(label + " cannot be negative");
		}
	}

	private static Instant truncateToDatabasePrecision(Instant timestamp) {
		return timestamp != null ? timestamp.truncatedTo(ChronoUnit.MICROS) : null;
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
