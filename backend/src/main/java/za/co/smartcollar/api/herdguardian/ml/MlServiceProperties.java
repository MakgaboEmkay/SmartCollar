package za.co.smartcollar.api.herdguardian.ml;

import jakarta.annotation.PostConstruct;
import java.net.URI;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "smartcollar.ml")
public class MlServiceProperties {

	private boolean enabled;
	private URI baseUrl = URI.create("http://127.0.0.1:8081");
	private String serviceApiKey;
	private Duration connectTimeout = Duration.ofSeconds(2);
	private Duration responseTimeout = Duration.ofSeconds(3);
	private int minimumHistorySamples = 64;
	private int minimumHistoryDays = 7;
	private int minimumTrainingSamples = 64;
	private Duration maximumModelAge = Duration.ofDays(30);
	private Duration maximumTrainingDataAge = Duration.ofDays(90);
	private Duration futureClockSkew = Duration.ofMinutes(5);

	@PostConstruct
	void validate() {
		if (baseUrl == null
				|| !("http".equalsIgnoreCase(baseUrl.getScheme()) || "https".equalsIgnoreCase(baseUrl.getScheme()))
				|| baseUrl.getHost() == null
				|| baseUrl.getUserInfo() != null
				|| baseUrl.getQuery() != null
				|| baseUrl.getFragment() != null) {
			throw new IllegalStateException("ML service base URL must be an HTTP(S) origin without credentials");
		}
		if ("http".equalsIgnoreCase(baseUrl.getScheme()) && !isLoopback(baseUrl.getHost())) {
			throw new IllegalStateException("Non-loopback ML service URLs must use HTTPS");
		}
		if (enabled && (serviceApiKey == null || serviceApiKey.isBlank())) {
			throw new IllegalStateException("ML service authentication must be configured when ML integration is enabled");
		}
		if (!positive(connectTimeout) || !positive(responseTimeout)
				|| !positive(maximumModelAge) || !positive(maximumTrainingDataAge)
				|| futureClockSkew == null || futureClockSkew.isNegative()
				|| minimumHistorySamples < 1 || minimumHistoryDays < 1 || minimumTrainingSamples < 1) {
			throw new IllegalStateException("ML service limits and timeouts must be positive");
		}
	}

	private boolean positive(Duration value) {
		return value != null && !value.isZero() && !value.isNegative();
	}

	private boolean isLoopback(String host) {
		return "localhost".equalsIgnoreCase(host)
				|| "127.0.0.1".equals(host)
				|| "::1".equals(host)
				|| "[::1]".equals(host);
	}

	public boolean isEnabled() {
		return enabled;
	}

	public void setEnabled(boolean enabled) {
		this.enabled = enabled;
	}

	public URI getBaseUrl() {
		return baseUrl;
	}

	public void setBaseUrl(URI baseUrl) {
		this.baseUrl = baseUrl;
	}

	public String getServiceApiKey() {
		return serviceApiKey;
	}

	public void setServiceApiKey(String serviceApiKey) {
		this.serviceApiKey = serviceApiKey;
	}

	public Duration getConnectTimeout() {
		return connectTimeout;
	}

	public void setConnectTimeout(Duration connectTimeout) {
		this.connectTimeout = connectTimeout;
	}

	public Duration getResponseTimeout() {
		return responseTimeout;
	}

	public void setResponseTimeout(Duration responseTimeout) {
		this.responseTimeout = responseTimeout;
	}

	public int getMinimumHistorySamples() {
		return minimumHistorySamples;
	}

	public void setMinimumHistorySamples(int minimumHistorySamples) {
		this.minimumHistorySamples = minimumHistorySamples;
	}

	public int getMinimumHistoryDays() {
		return minimumHistoryDays;
	}

	public void setMinimumHistoryDays(int minimumHistoryDays) {
		this.minimumHistoryDays = minimumHistoryDays;
	}

	public int getMinimumTrainingSamples() {
		return minimumTrainingSamples;
	}

	public void setMinimumTrainingSamples(int minimumTrainingSamples) {
		this.minimumTrainingSamples = minimumTrainingSamples;
	}

	public Duration getMaximumModelAge() {
		return maximumModelAge;
	}

	public void setMaximumModelAge(Duration maximumModelAge) {
		this.maximumModelAge = maximumModelAge;
	}

	public Duration getMaximumTrainingDataAge() {
		return maximumTrainingDataAge;
	}

	public void setMaximumTrainingDataAge(Duration maximumTrainingDataAge) {
		this.maximumTrainingDataAge = maximumTrainingDataAge;
	}

	public Duration getFutureClockSkew() {
		return futureClockSkew;
	}

	public void setFutureClockSkew(Duration futureClockSkew) {
		this.futureClockSkew = futureClockSkew;
	}
}
