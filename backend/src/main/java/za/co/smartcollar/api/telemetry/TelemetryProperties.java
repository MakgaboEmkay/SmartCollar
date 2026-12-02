package za.co.smartcollar.api.telemetry;

import jakarta.annotation.PostConstruct;
import java.time.Duration;
import java.time.Period;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "smartcollar.telemetry")
public class TelemetryProperties {

	private Duration backfillWindow = Duration.ofDays(30);
	private Duration futureClockSkew = Duration.ofMinutes(5);
	private int maxBatchSize = 100;
	private Period retentionPeriod = Period.ofMonths(12);

	@PostConstruct
	void validate() {
		if (backfillWindow == null || backfillWindow.isZero() || backfillWindow.isNegative()) {
			throw new IllegalStateException("Telemetry backfill window must be positive");
		}
		if (futureClockSkew == null || futureClockSkew.isNegative()) {
			throw new IllegalStateException("Telemetry future clock skew cannot be negative");
		}
		if (maxBatchSize < 1 || maxBatchSize > 100) {
			throw new IllegalStateException("Telemetry batch size must be between 1 and 100");
		}
		if (retentionPeriod == null || retentionPeriod.isZero() || retentionPeriod.isNegative()) {
			throw new IllegalStateException("Telemetry retention period must be positive");
		}
	}

	public Duration getBackfillWindow() {
		return backfillWindow;
	}

	public void setBackfillWindow(Duration backfillWindow) {
		this.backfillWindow = backfillWindow;
	}

	public Duration getFutureClockSkew() {
		return futureClockSkew;
	}

	public void setFutureClockSkew(Duration futureClockSkew) {
		this.futureClockSkew = futureClockSkew;
	}

	public int getMaxBatchSize() {
		return maxBatchSize;
	}

	public void setMaxBatchSize(int maxBatchSize) {
		this.maxBatchSize = maxBatchSize;
	}

	public Period getRetentionPeriod() {
		return retentionPeriod;
	}

	public void setRetentionPeriod(Period retentionPeriod) {
		this.retentionPeriod = retentionPeriod;
	}
}
