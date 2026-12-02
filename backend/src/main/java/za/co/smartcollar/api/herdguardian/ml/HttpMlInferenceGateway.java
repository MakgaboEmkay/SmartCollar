package za.co.smartcollar.api.herdguardian.ml;

import java.time.Duration;
import java.time.Instant;
import java.util.Set;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatusCode;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.ObjectMapper;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome.Status;

@Component
public class HttpMlInferenceGateway implements MlInferenceGateway {

	private static final Logger LOGGER = LoggerFactory.getLogger(HttpMlInferenceGateway.class);
	private static final Set<String> RISK_CATEGORIES = Set.of("ANOMALOUS_PATTERN", "NO_ANOMALY_FLAG");
	private static final Set<String> FEATURE_NAMES =
			Set.of("activityPercent", "temperatureC", "gpsDisplacement", "movementState");
	private static final String MODEL_VERSION_PATTERN = "^if-v1-[0-9a-f]{16}$";
	private static final String DATASET_VERSION_PATTERN = "^sha256:[0-9a-f]{64}$";

	private final RestClient restClient;
	private final MlServiceProperties properties;
	private final ObjectMapper objectMapper;

	public HttpMlInferenceGateway(
			RestClient mlServiceRestClient,
			MlServiceProperties properties,
			ObjectMapper objectMapper) {
		this.restClient = mlServiceRestClient;
		this.properties = properties;
		this.objectMapper = objectMapper;
	}

	@Override
	public MlInferenceOutcome infer(TelemetryReading reading, Long animalId) {
		if (!properties.isEnabled()) {
			return MlInferenceOutcome.unavailable(Status.SERVICE_UNAVAILABLE, "ML_INTEGRATION_DISABLED");
		}
		if (!"PHYSICAL".equals(reading.getDataOrigin()) || reading.getAssignmentId() == null) {
			return MlInferenceOutcome.unavailable(Status.INVALID_RESPONSE, "INELIGIBLE_TELEMETRY");
		}

		MlInferenceRequest request = new MlInferenceRequest(new MlInferenceRequest.Observation(
				reading.getFarmId(),
				animalId,
				reading.getCollarId(),
				reading.getAssignmentId(),
				reading.getEventUuid(),
				reading.getMeasuredAt(),
				reading.getReceivedAt(),
				reading.getDataOrigin(),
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
				reading.getSchemaVersion()));

		String payload;
		try {
			payload = restClient.post()
					.uri("/v1/inference")
					.header("X-ML-Service-Key", properties.getServiceApiKey())
					.body(request)
					.retrieve()
					.body(String.class);
		} catch (HttpStatusCodeException error) {
			return handleHttpFailure(error.getStatusCode());
		} catch (RestClientException error) {
			LOGGER.warn("ML inference service is unavailable");
			return MlInferenceOutcome.unavailable(Status.SERVICE_UNAVAILABLE, "SERVICE_UNAVAILABLE");
		}

		if (payload == null || payload.isBlank()) {
			return invalidResponse();
		}
		MlInferenceResponse response;
		try {
			response = objectMapper.readValue(payload, MlInferenceResponse.class);
		} catch (JacksonException error) {
			return invalidResponse();
		}
		Status validation = validate(response, reading, animalId, Instant.now());
		if (validation != Status.COMPLETED) {
			String code = validation == Status.MODEL_STALE ? "MODEL_STALE"
					: validation == Status.MODEL_NOT_READY ? "MODEL_NOT_READY" : "INVALID_RESPONSE";
			return MlInferenceOutcome.unavailable(validation, code);
		}
		return MlInferenceOutcome.completed(response);
	}

	private MlInferenceOutcome handleHttpFailure(HttpStatusCode status) {
		if (status.value() == 503) {
			return MlInferenceOutcome.unavailable(Status.MODEL_NOT_READY, "MODEL_NOT_READY");
		}
		if (status.value() == 422) {
			return MlInferenceOutcome.unavailable(Status.INSUFFICIENT_HISTORY, "NO_BEHAVIORAL_FEATURES");
		}
		LOGGER.warn("ML inference service returned an unsuccessful status");
		return MlInferenceOutcome.unavailable(Status.SERVICE_UNAVAILABLE, "SERVICE_UNAVAILABLE");
	}

	private Status validate(
			MlInferenceResponse response,
			TelemetryReading reading,
			Long animalId,
			Instant now) {
		if (response == null
				|| !same(response.farmId(), reading.getFarmId())
				|| !same(response.animalId(), animalId)
				|| !same(response.collarId(), reading.getCollarId())
				|| !same(response.assignmentId(), reading.getAssignmentId())
				|| response.eventUuid() == null
				|| !response.eventUuid().toString().equalsIgnoreCase(reading.getEventUuid())
				|| response.modelVersion() == null
				|| !response.modelVersion().matches(MODEL_VERSION_PATTERN)
				|| response.anomalyScore() == null
				|| response.anomalyScore().signum() < 0
				|| !RISK_CATEGORIES.contains(response.riskCategory())
				|| response.explanation() == null
				|| response.explanation().isBlank()
				|| response.explanation().length() > 4096
				|| !validFeatureDeviations(response)
				|| response.uncertainty() == null
				|| !Boolean.FALSE.equals(response.uncertainty().calibratedProbability())
				|| response.uncertainty().message() == null
				|| response.uncertainty().trainingSampleCount() == null
				|| response.uncertainty().trainingSampleCount() < properties.getMinimumTrainingSamples()
				|| !validProvenance(response, reading)
				|| response.modelTrainedAt() == null
				|| response.trainingPeriodStart() == null
				|| response.trainingPeriodEnd() == null
				|| response.trainingPeriodEnd().isBefore(response.trainingPeriodStart())
				|| response.modelTrainedAt().isAfter(now.plus(properties.getFutureClockSkew()))
				|| response.trainingPeriodEnd().isAfter(now.plus(properties.getFutureClockSkew()))) {
			return response != null
							&& response.uncertainty() != null
							&& response.uncertainty().trainingSampleCount() != null
							&& response.uncertainty().trainingSampleCount() < properties.getMinimumTrainingSamples()
					? Status.MODEL_NOT_READY
					: Status.INVALID_RESPONSE;
		}

		Duration modelAge = Duration.between(response.modelTrainedAt(), now);
		Duration dataAge = Duration.between(response.trainingPeriodEnd(), now);
		if (modelAge.compareTo(properties.getMaximumModelAge()) > 0
				|| dataAge.compareTo(properties.getMaximumTrainingDataAge()) > 0) {
			return Status.MODEL_STALE;
		}
		return Status.COMPLETED;
	}

	private boolean validFeatureDeviations(MlInferenceResponse response) {
		if (response.featureDeviations() == null || response.featureDeviations().isEmpty()
				|| response.featureDeviations().size() > FEATURE_NAMES.size()) {
			return false;
		}
		Set<String> seen = new java.util.HashSet<>();
		for (MlFeatureDeviation deviation : response.featureDeviations()) {
			if (deviation == null
					|| !FEATURE_NAMES.contains(deviation.feature())
					|| !seen.add(deviation.feature())
					|| deviation.unit() == null
					|| deviation.unit().isBlank()
					|| deviation.missing() == null
					|| deviation.unseenCategory() == null
					|| (!deviation.missing()
							&& (deviation.observedValue() == null || deviation.observedValue().isNull()))
					|| (deviation.observedValue() != null
							&& !deviation.observedValue().isNull()
							&& !deviation.observedValue().isNumber()
							&& !deviation.observedValue().isTextual())
					|| (deviation.trainingMissingRate() != null
							&& (deviation.trainingMissingRate().signum() < 0
									|| deviation.trainingMissingRate().compareTo(java.math.BigDecimal.ONE) > 0))
					|| (deviation.trainingFrequency() != null
							&& (deviation.trainingFrequency().signum() < 0
									|| deviation.trainingFrequency().compareTo(java.math.BigDecimal.ONE) > 0))) {
				return false;
			}
		}
		return true;
	}

	private boolean validProvenance(MlInferenceResponse response, TelemetryReading reading) {
		MlInferenceResponse.Provenance provenance = response.provenance();
		return provenance != null
				&& "PHYSICAL".equals(provenance.observedDataOrigin())
				&& "PHYSICAL".equals(provenance.trainingDataOrigin())
				&& Boolean.FALSE.equals(provenance.isSimulated())
				&& provenance.assignmentId() != null
				&& provenance.assignmentId().equals(reading.getAssignmentId())
				&& provenance.collarId() != null
				&& provenance.collarId().equals(reading.getCollarId())
				&& reading.getMeasuredAt().equals(provenance.measuredAt())
				&& java.util.Objects.equals(reading.getReceivedAt(), provenance.receivedAt())
				&& provenance.trainingDatasetVersion() != null
				&& provenance.trainingDatasetVersion().matches(DATASET_VERSION_PATTERN);
	}

	private boolean same(Long first, Long second) {
		return first != null && first.equals(second);
	}

	private MlInferenceOutcome invalidResponse() {
		LOGGER.warn("ML inference service returned an invalid response");
		return MlInferenceOutcome.unavailable(Status.INVALID_RESPONSE, "INVALID_RESPONSE");
	}
}
