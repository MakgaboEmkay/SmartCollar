package za.co.smartcollar.api.herdguardian;

import jakarta.annotation.PostConstruct;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "smartcollar.herd-guardian")
public class HerdGuardianProperties {

	private Duration baselineWindow = Duration.ofDays(90);
	private Duration alertFreshnessWindow = Duration.ofMinutes(15);
	private int minimumSamples = 10;
	private int maximumSamples = 5000;

	@PostConstruct
	void validate() {
		if (baselineWindow == null || baselineWindow.isZero() || baselineWindow.isNegative()) {
			throw new IllegalStateException("Herd Guardian baseline window must be positive");
		}
		if (alertFreshnessWindow == null || alertFreshnessWindow.isNegative()) {
			throw new IllegalStateException("Herd Guardian alert freshness window cannot be negative");
		}
		if (minimumSamples < 5 || minimumSamples > 1000) {
			throw new IllegalStateException("Herd Guardian minimum samples must be between 5 and 1000");
		}
		if (maximumSamples < minimumSamples || maximumSamples > 50000) {
			throw new IllegalStateException(
					"Herd Guardian maximum samples must be at least minimum samples and no more than 50000");
		}
	}

	public Duration getBaselineWindow() {
		return baselineWindow;
	}

	public void setBaselineWindow(Duration baselineWindow) {
		this.baselineWindow = baselineWindow;
	}

	public Duration getAlertFreshnessWindow() {
		return alertFreshnessWindow;
	}

	public void setAlertFreshnessWindow(Duration alertFreshnessWindow) {
		this.alertFreshnessWindow = alertFreshnessWindow;
	}

	public int getMinimumSamples() {
		return minimumSamples;
	}

	public void setMinimumSamples(int minimumSamples) {
		this.minimumSamples = minimumSamples;
	}

	public int getMaximumSamples() {
		return maximumSamples;
	}

	public void setMaximumSamples(int maximumSamples) {
		this.maximumSamples = maximumSamples;
	}
}
