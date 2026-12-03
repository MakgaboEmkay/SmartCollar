package za.co.smartcollar.api.telemetry;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import za.co.smartcollar.api.device.DevicePrincipal;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.herdguardian.HerdGuardianProcessingService;
import za.co.smartcollar.api.repository.TelemetryReadingRepository;
import za.co.smartcollar.api.repository.SimulatedGatewayRejectedReadingRepository;
import za.co.smartcollar.api.telemetry.dto.TelemetryBatchRequest;
import za.co.smartcollar.api.telemetry.dto.TelemetryBatchResponse;
import za.co.smartcollar.api.telemetry.dto.TelemetryReadingRequest;
import za.co.smartcollar.api.telemetry.dto.TelemetryReadingResult;

@Service
public class TelemetryIngestionService {

	private static final Logger LOGGER = LoggerFactory.getLogger(TelemetryIngestionService.class);
	private static final Set<String> GPS_FIX_STATUSES = Set.of("NO_FIX", "FIX_2D", "FIX_3D", "UNKNOWN");
	private static final Set<String> MOVEMENT_STATES = Set.of("RESTING", "WALKING", "ACTIVE", "UNKNOWN");
	private static final Set<String> BATTERY_CONDITIONS = Set.of("NORMAL", "LOW", "CRITICAL", "UNKNOWN");
	private static final Set<String> LORA_STATUSES = Set.of("CONNECTED", "DEGRADED", "DISCONNECTED", "UNKNOWN");
	private static final Set<String> ESP32_STATUSES = Set.of("OK", "WARNING", "ERROR", "OFFLINE", "UNKNOWN");

	private final TelemetryProperties properties;
	private final TelemetryReadingRepository readingRepository;
	private final TelemetryReadingWriter readingWriter;
	private final HerdGuardianProcessingService herdGuardianProcessingService;
	private final SimulatedGatewayRejectedReadingRepository rejectedReadingRepository;

	public TelemetryIngestionService(
			TelemetryProperties properties,
			TelemetryReadingRepository readingRepository,
			TelemetryReadingWriter readingWriter,
			HerdGuardianProcessingService herdGuardianProcessingService,
			SimulatedGatewayRejectedReadingRepository rejectedReadingRepository) {
		this.properties = properties;
		this.readingRepository = readingRepository;
		this.readingWriter = readingWriter;
		this.herdGuardianProcessingService = herdGuardianProcessingService;
		this.rejectedReadingRepository = rejectedReadingRepository;
	}

	public TelemetryBatchResponse ingest(DevicePrincipal principal, TelemetryBatchRequest batch) {
		if (principal == null) {
			throw new IllegalArgumentException("Device authentication is required");
		}
		if (batch == null || batch.readings() == null || batch.readings().isEmpty()) {
			throw new IllegalArgumentException("Telemetry batch must contain at least one reading");
		}
		if (batch.readings().size() > properties.getMaxBatchSize()) {
			throw new IllegalArgumentException(
					"Telemetry batch cannot contain more than " + properties.getMaxBatchSize() + " readings");
		}

		Instant now = Instant.now();
		List<TelemetryReadingResult> results = new ArrayList<>(batch.readings().size());
		for (TelemetryReadingRequest request : batch.readings()) {
			String providedEventUuid = request == null ? null : request.eventUuid();
			String eventUuid = normalizeEventUuid(providedEventUuid);
			if (eventUuid == null) {
				results.add(rejected(providedEventUuid, "eventUuid must be a canonical UUID"));
				continue;
			}

			Optional<TelemetryReading> existing = readingRepository
					.findByCollarIdAndEventUuid(principal.collarId(), eventUuid);
			if (existing.isPresent()) {
				herdGuardianProcessingService.processReading(existing.get().getReadingId());
				resolveRejectedReading(principal.collarId(), eventUuid);
				results.add(duplicate(existing.get()));
				continue;
			}

			Validation validation = validate(request, eventUuid, now);
			if (validation.reason() != null) {
				results.add(rejected(eventUuid, validation.reason()));
				continue;
			}

			TelemetryReadingResult result;
			try {
				result = readingWriter.write(principal, validation.reading());
			} catch (DataIntegrityViolationException exception) {
				Optional<TelemetryReading> duplicate = readingRepository
						.findByCollarIdAndEventUuid(principal.collarId(), eventUuid);
				if (duplicate.isPresent()) {
					result = duplicate(duplicate.get());
				} else {
					LOGGER.warn(
							"Telemetry storage rejected collar {} event {}",
							principal.collarId(),
							eventUuid);
					result = rejected(eventUuid, "Reading violates telemetry storage constraints");
				}
			}
			if (("ACCEPTED".equals(result.status()) || "DUPLICATE".equals(result.status()))
					&& result.readingId() != null) {
				herdGuardianProcessingService.processReading(result.readingId());
				resolveRejectedReading(principal.collarId(), eventUuid);
			}
			results.add(result);
		}

		int accepted = count(results, "ACCEPTED");
		int duplicates = count(results, "DUPLICATE");
		return new TelemetryBatchResponse(accepted, duplicates, results.size() - accepted - duplicates, results);
	}

	private void resolveRejectedReading(Long collarId, String eventUuid) {
		rejectedReadingRepository.findByCollarIdAndEventUuid(collarId, eventUuid)
				.ifPresent(rejected -> {
					rejected.resolve();
					rejectedReadingRepository.save(rejected);
				});
	}

	private Validation validate(TelemetryReadingRequest request, String eventUuid, Instant now) {
		if (request == null) {
			return invalid("Reading must not be null");
		}
		if (request.measuredAt() == null || request.measuredAt().isBlank()) {
			return invalid("measuredAt is required");
		}

		Instant measuredAt;
		try {
			measuredAt = Instant.parse(request.measuredAt()).truncatedTo(ChronoUnit.MICROS);
		} catch (DateTimeParseException exception) {
			return invalid("measuredAt must be an ISO-8601 timestamp");
		}
		if (measuredAt.isBefore(now.minus(properties.getBackfillWindow()))) {
			return invalid("measuredAt is older than the permitted offline backfill window");
		}
		if (measuredAt.isAfter(now.plus(properties.getFutureClockSkew()))) {
			return invalid("measuredAt exceeds the permitted future clock skew");
		}
		if (request.schemaVersion() == null || request.schemaVersion() != 1) {
			return invalid("schemaVersion is unsupported");
		}

		String gpsFixStatus = normalizeStatus(request.gpsFixStatus());
		String movementState = normalizeStatus(request.movementState());
		String batteryCondition = normalizeStatus(request.batteryCondition());
		String loraStatus = normalizeStatus(request.loraCommunicationStatus());
		String esp32Status = normalizeStatus(request.esp32Status());
		if (!isAllowed(GPS_FIX_STATUSES, gpsFixStatus)) {
			return invalid("gpsFixStatus is missing or unsupported");
		}
		if (!isAllowed(MOVEMENT_STATES, movementState)) {
			return invalid("movementState is missing or unsupported");
		}
		if (!isAllowed(BATTERY_CONDITIONS, batteryCondition)) {
			return invalid("batteryCondition is missing or unsupported");
		}
		if (!isAllowed(LORA_STATUSES, loraStatus)) {
			return invalid("loraCommunicationStatus is missing or unsupported");
		}
		if (!isAllowed(ESP32_STATUSES, esp32Status)) {
			return invalid("esp32Status is missing or unsupported");
		}
		if (request.activityPercent() != null && !between(request.activityPercent(), 0, 100)) {
			return invalid("activityPercent must be between 0 and 100");
		}
		if (request.batteryPercent() != null && !between(request.batteryPercent(), 0, 100)) {
			return invalid("batteryPercent must be between 0 and 100");
		}
		if (request.loraRssiDbm() != null
				&& (request.loraRssiDbm() < -200 || request.loraRssiDbm() > 0)) {
			return invalid("loraRssiDbm must be between -200 and 0");
		}

		boolean hasLatitude = request.gpsLatitude() != null;
		boolean hasLongitude = request.gpsLongitude() != null;
		if (hasLatitude != hasLongitude) {
			return invalid("gpsLatitude and gpsLongitude must be provided together");
		}
		if ((gpsFixStatus.equals("FIX_2D") || gpsFixStatus.equals("FIX_3D")) && !hasLatitude) {
			return invalid("GPS coordinates are required when a fix is reported");
		}
		if (gpsFixStatus.equals("NO_FIX") && hasLatitude) {
			return invalid("GPS coordinates must be omitted when gpsFixStatus is NO_FIX");
		}
		if (hasLatitude
				&& (request.gpsLatitude().compareTo(BigDecimal.valueOf(-90)) < 0
						|| request.gpsLatitude().compareTo(BigDecimal.valueOf(90)) > 0
						|| request.gpsLongitude().compareTo(BigDecimal.valueOf(-180)) < 0
						|| request.gpsLongitude().compareTo(BigDecimal.valueOf(180)) > 0)) {
			return invalid("GPS coordinates are outside valid latitude or longitude ranges");
		}

		try {
			BigDecimal latitude = scale(request.gpsLatitude(), 6);
			BigDecimal longitude = scale(request.gpsLongitude(), 6);
			BigDecimal activity = scale(request.activityPercent(), 2);
			BigDecimal temperature = scale(request.temperatureC(), 2);
			BigDecimal battery = scale(request.batteryPercent(), 2);
			if (temperature != null && temperature.precision() > 5) {
				return invalid("temperatureC exceeds the supported numeric range");
			}
			ValidatedTelemetryReading reading = new ValidatedTelemetryReading(
					eventUuid,
					measuredAt,
					latitude,
					longitude,
					gpsFixStatus,
					activity,
					movementState,
					temperature,
					battery,
					batteryCondition,
					loraStatus,
					request.loraRssiDbm() == null ? null : request.loraRssiDbm().shortValue(),
					esp32Status,
					request.schemaVersion().shortValue());
			return new Validation(reading, null);
		} catch (ArithmeticException exception) {
			return invalid("Numeric values exceed the supported database precision");
		}
	}

	private BigDecimal scale(BigDecimal value, int scale) {
		return value == null ? null : value.setScale(scale, RoundingMode.UNNECESSARY);
	}

	private boolean between(BigDecimal value, int minimum, int maximum) {
		return value.compareTo(BigDecimal.valueOf(minimum)) >= 0
				&& value.compareTo(BigDecimal.valueOf(maximum)) <= 0;
	}

	private String normalizeStatus(String value) {
		return value == null ? null : value.trim().toUpperCase(Locale.ROOT);
	}

	private boolean isAllowed(Set<String> allowedValues, String value) {
		return value != null && allowedValues.contains(value);
	}

	private String normalizeEventUuid(String value) {
		if (value == null) {
			return null;
		}
		try {
			UUID uuid = UUID.fromString(value);
			return uuid.toString().equalsIgnoreCase(value) ? uuid.toString() : null;
		} catch (IllegalArgumentException exception) {
			return null;
		}
	}

	private Validation invalid(String reason) {
		return new Validation(null, reason);
	}

	private TelemetryReadingResult rejected(String eventUuid, String reason) {
		return new TelemetryReadingResult(eventUuid, "REJECTED", reason, null, null);
	}

	private TelemetryReadingResult duplicate(TelemetryReading reading) {
		return new TelemetryReadingResult(
				reading.getEventUuid(), "DUPLICATE", "Event UUID was already received",
				reading.getReadingId(), reading.getReceivedAt());
	}

	private int count(List<TelemetryReadingResult> results, String status) {
		return (int) results.stream().filter(result -> result.status().equals(status)).count();
	}

	private record Validation(ValidatedTelemetryReading reading, String reason) {
	}
}
