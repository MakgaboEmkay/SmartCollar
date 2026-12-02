package za.co.smartcollar.api.herdguardian.ml;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withException;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import java.io.IOException;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;
import za.co.smartcollar.api.entity.TelemetryReading;
import za.co.smartcollar.api.herdguardian.ml.MlInferenceOutcome.Status;

class HttpMlInferenceGatewayTest {

	private final ObjectMapper objectMapper = JsonMapper.builder().build();

	@Test
	void sendsAuthenticatedBackendEnrichedObservationAndValidatesModelProvenance() throws Exception {
		Instant now = Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MICROS);
		TelemetryReading reading = reading(now);
		RestClient.Builder builder = RestClient.builder().baseUrl("http://127.0.0.1:8081");
		MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
		server.expect(requestTo("http://127.0.0.1:8081/v1/inference"))
				.andExpect(method(HttpMethod.POST))
				.andExpect(header("X-ML-Service-Key", "test-service-key"))
				.andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
				.andExpect(content().json("""
						{"observation":{"farmId":12,"animalId":34,"collarId":56,
						"assignmentId":78,"eventUuid":"%s","dataOrigin":"PHYSICAL"}}
						""".formatted(reading.getEventUuid())))
				.andRespond(withSuccess(responseJson(reading, now), MediaType.APPLICATION_JSON));
		HttpMlInferenceGateway gateway = new HttpMlInferenceGateway(
				builder.build(), properties(), objectMapper);

		var outcome = gateway.infer(reading, 34L);

		assertThat(outcome.status()).isEqualTo(Status.COMPLETED);
		assertThat(outcome.response().anomalyScore()).isEqualByComparingTo("0.42");
		assertThat(outcome.response().provenance().trainingDatasetVersion())
				.isEqualTo("sha256:" + "a".repeat(64));
		server.verify();
	}

	@Test
	void mapsMissingPromotedModelToExplicitNotReadyOutcome() {
		RestClient.Builder builder = RestClient.builder().baseUrl("http://127.0.0.1:8081");
		MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
		server.expect(requestTo("http://127.0.0.1:8081/v1/inference"))
				.andRespond(withStatus(HttpStatus.SERVICE_UNAVAILABLE));
		HttpMlInferenceGateway gateway = new HttpMlInferenceGateway(
				builder.build(), properties(), objectMapper);

		var outcome = gateway.infer(reading(Instant.now()), 34L);

		assertThat(outcome.status()).isEqualTo(Status.MODEL_NOT_READY);
		assertThat(outcome.response()).isNull();
		server.verify();
	}

	@Test
	void rejectsStaleModelsAndMapsInsufficientHistory() {
		Instant measuredAt = Instant.now();
		TelemetryReading reading = reading(measuredAt);
		RestClient.Builder staleBuilder = RestClient.builder().baseUrl("http://127.0.0.1:8081");
		MockRestServiceServer staleServer = MockRestServiceServer.bindTo(staleBuilder).build();
		staleServer.expect(requestTo("http://127.0.0.1:8081/v1/inference"))
				.andRespond(withSuccess(
						responseJson(reading, measuredAt.minus(Duration.ofDays(31))),
						MediaType.APPLICATION_JSON));
		HttpMlInferenceGateway staleGateway = new HttpMlInferenceGateway(
				staleBuilder.build(), properties(), objectMapper);

		assertThat(staleGateway.infer(reading, 34L).status()).isEqualTo(Status.MODEL_STALE);
		staleServer.verify();

		RestClient.Builder insufficientBuilder = RestClient.builder().baseUrl("http://127.0.0.1:8081");
		MockRestServiceServer insufficientServer = MockRestServiceServer.bindTo(insufficientBuilder).build();
		insufficientServer.expect(requestTo("http://127.0.0.1:8081/v1/inference"))
				.andRespond(withStatus(HttpStatus.UNPROCESSABLE_ENTITY));
		HttpMlInferenceGateway insufficientGateway = new HttpMlInferenceGateway(
				insufficientBuilder.build(), properties(), objectMapper);

		assertThat(insufficientGateway.infer(reading, 34L).status())
				.isEqualTo(Status.INSUFFICIENT_HISTORY);
		insufficientServer.verify();
	}

	@Test
	void rejectsMalformedInferenceResponsesAndHandlesNetworkErrors() {
		RestClient.Builder invalidBuilder = RestClient.builder().baseUrl("http://127.0.0.1:8081");
		MockRestServiceServer invalidServer = MockRestServiceServer.bindTo(invalidBuilder).build();
		invalidServer.expect(requestTo("http://127.0.0.1:8081/v1/inference"))
				.andRespond(withSuccess("{\"riskCategory\":\"DISEASE\"}", MediaType.APPLICATION_JSON));
		HttpMlInferenceGateway invalidGateway = new HttpMlInferenceGateway(
				invalidBuilder.build(), properties(), objectMapper);

		assertThat(invalidGateway.infer(reading(Instant.now()), 34L).status())
				.isEqualTo(Status.INVALID_RESPONSE);
		invalidServer.verify();

		RestClient.Builder unavailableBuilder = RestClient.builder().baseUrl("http://127.0.0.1:8081");
		MockRestServiceServer unavailableServer = MockRestServiceServer.bindTo(unavailableBuilder).build();
		unavailableServer.expect(requestTo("http://127.0.0.1:8081/v1/inference"))
				.andRespond(withException(new IOException("simulated network error")));
		HttpMlInferenceGateway unavailableGateway = new HttpMlInferenceGateway(
				unavailableBuilder.build(), properties(), objectMapper);

		assertThat(unavailableGateway.infer(reading(Instant.now()), 34L).status())
				.isEqualTo(Status.SERVICE_UNAVAILABLE);
		unavailableServer.verify();
	}

	private MlServiceProperties properties() {
		MlServiceProperties properties = new MlServiceProperties();
		properties.setEnabled(true);
		properties.setServiceApiKey("test-service-key");
		properties.setMinimumTrainingSamples(64);
		return properties;
	}

	private TelemetryReading reading(Instant measuredAt) {
		return new TelemetryReading(
				"97f2ca8b-77c1-4cf3-95e0-57ebc4da6d7f",
				56L,
				12L,
				78L,
				"PHYSICAL",
				measuredAt,
				measuredAt.plusSeconds(2),
				null,
				null,
				"NO_FIX",
				new BigDecimal("50.00"),
				"WALKING",
				new BigDecimal("38.20"),
				new BigDecimal("80.00"),
				"NORMAL",
				"CONNECTED",
				(short) -80,
				"OK",
				(short) 1);
	}

	private String responseJson(TelemetryReading reading, Instant now) {
		return """
				{
				  "animalId": 34,
				  "farmId": 12,
				  "collarId": 56,
				  "assignmentId": 78,
				  "eventUuid": "%s",
				  "modelVersion": "if-v1-0123456789abcdef",
				  "modelTrainedAt": "%s",
				  "trainingPeriodStart": "%s",
				  "trainingPeriodEnd": "%s",
				  "anomalyScore": 0.42,
				  "riskCategory": "ANOMALOUS_PATTERN",
				  "featureDeviations": [{
				    "feature": "activityPercent",
				    "unit": "%%",
				    "observedValue": 50.0,
				    "trainingMedian": 35.0,
				    "trainingMad": 15.0,
				    "robustDeviation": 1.2,
				    "missing": false,
				    "trainingMissingRate": 0.0,
				    "trainingFrequency": null,
				    "unseenCategory": false
				  }],
				  "explanation": "Unusual pattern, not a diagnosis.",
				  "uncertainty": {
				    "calibratedProbability": false,
				    "message": "Score is not a probability.",
				    "trainingSampleCount": 100
				  },
				  "provenance": {
				    "observedDataOrigin": "PHYSICAL",
				    "trainingDataOrigin": "PHYSICAL",
				    "trainingDatasetVersion": "sha256:%s",
				    "measuredAt": "%s",
				    "receivedAt": "%s",
				    "assignmentId": 78,
				    "collarId": 56,
				    "isSimulated": false
				  }
				}
				""".formatted(
				reading.getEventUuid(),
				now.minusSeconds(60),
				now.minusSeconds(86400),
				now.minusSeconds(60),
				"a".repeat(64),
				reading.getMeasuredAt(),
				reading.getReceivedAt());
	}
}
