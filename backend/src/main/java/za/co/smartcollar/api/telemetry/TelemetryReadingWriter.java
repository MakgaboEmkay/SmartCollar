package za.co.smartcollar.api.telemetry;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.CollarAnimalAssignment;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.repository.CollarAnimalAssignmentRepository;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.telemetry.dto.TelemetryReadingResult;

@Service
public class TelemetryReadingWriter {

	private final CollarRepository collarRepository;
	private final CollarAnimalAssignmentRepository assignmentRepository;
	private final TelemetryReadingRepository readingRepository;

	public TelemetryReadingWriter(
			CollarRepository collarRepository,
			CollarAnimalAssignmentRepository assignmentRepository,
			TelemetryReadingRepository readingRepository) {
		this.collarRepository = collarRepository;
		this.assignmentRepository = assignmentRepository;
		this.readingRepository = readingRepository;
	}

	@Transactional(propagation = Propagation.REQUIRES_NEW)
	public TelemetryReadingResult write(
			DevicePrincipal principal, ValidatedTelemetryReading sample) {
		Collar collar = collarRepository.findByIdAndFarm_Id(principal.collarId(), principal.farmId())
				.orElse(null);
		if (collar == null || !collar.isActive()) {
			return rejected(sample.eventUuid(), "The registered collar is inactive or unavailable");
		}

		String origin = switch (collar.getCollarType()) {
			case "SIMULATED" -> "SIMULATED";
			case "PHYSICAL" -> "PHYSICAL";
			default -> throw new IllegalStateException("Registered collar has an unsupported collar type");
		};

		List<CollarAnimalAssignment> assignments = assignmentRepository.findMatchingAssignments(
				principal.collarId(), principal.farmId(), sample.measuredAt());
		if (assignments.size() > 1) {
			return rejected(sample.eventUuid(), "Multiple historical animal assignments match this measurement");
		}
		Long assignmentId = assignments.isEmpty() ? null : assignments.get(0).getAssignmentId();
		if (assignmentId == null && collar.getAnimalId() != null) {
			return rejected(sample.eventUuid(), "No historical animal assignment matches this measurement");
		}

		Instant receivedAt = Instant.now().truncatedTo(ChronoUnit.MICROS);
		TelemetryReading reading = new TelemetryReading(
				sample.eventUuid(),
				principal.collarId(),
				principal.farmId(),
				assignmentId,
				origin,
				sample.measuredAt(),
				receivedAt,
				sample.gpsLatitude(),
				sample.gpsLongitude(),
				sample.gpsFixStatus(),
				sample.activityPercent(),
				sample.movementState(),
				sample.temperatureC(),
				sample.batteryPercent(),
				sample.batteryCondition(),
				sample.loraCommunicationStatus(),
				sample.loraRssiDbm(),
				sample.esp32Status(),
				sample.schemaVersion());
		readingRepository.saveAndFlush(reading);
		collar.setLastSeenAt(receivedAt);
		collarRepository.save(collar);

		return new TelemetryReadingResult(
				sample.eventUuid(), "ACCEPTED", null, reading.getReadingId(), receivedAt);
	}

	private TelemetryReadingResult rejected(String eventUuid, String reason) {
		return new TelemetryReadingResult(eventUuid, "REJECTED", reason, null, null);
	}
}
