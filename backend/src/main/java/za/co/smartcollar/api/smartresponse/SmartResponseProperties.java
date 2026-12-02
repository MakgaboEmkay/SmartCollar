package za.co.smartcollar.api.smartresponse;

import jakarta.annotation.PostConstruct;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "smartcollar.smart-response")
public class SmartResponseProperties {

	private Duration dispatchInterval = Duration.ofSeconds(15);
	private Duration providerUnavailableRetryDelay = Duration.ofMinutes(5);
	private Duration retryInitialDelay = Duration.ofSeconds(30);
	private Duration retryMaximumDelay = Duration.ofMinutes(30);
	private Duration attemptLease = Duration.ofMinutes(2);
	private int maximumAttempts = 5;
	private List<EscalationRule> escalationRules = new ArrayList<>(List.of(
			new EscalationRule("HIGH", Duration.ofMinutes(5), SmartResponseChannel.SMS),
			new EscalationRule("HIGH", Duration.ofMinutes(10), SmartResponseChannel.VOICE_CALL),
			new EscalationRule("MODERATE", Duration.ofMinutes(30), SmartResponseChannel.SMS)));

	@PostConstruct
	void validate() {
		requirePositive(dispatchInterval, "dispatch interval");
		requirePositive(providerUnavailableRetryDelay, "provider retry delay");
		requirePositive(retryInitialDelay, "initial retry delay");
		requirePositive(retryMaximumDelay, "maximum retry delay");
		requirePositive(attemptLease, "attempt lease");
		if (retryMaximumDelay.compareTo(retryInitialDelay) < 0) {
			throw new IllegalStateException("SmartResponse maximum retry delay must not be less than the initial delay");
		}
		if (maximumAttempts < 1 || maximumAttempts > 20) {
			throw new IllegalStateException("SmartResponse maximum attempts must be between 1 and 20");
		}
		Set<String> uniqueRules = new HashSet<>();
		for (EscalationRule rule : escalationRules) {
			if (rule == null || rule.severity == null
					|| (!rule.severity.equals("HIGH") && !rule.severity.equals("MODERATE"))
					|| rule.channel == null || rule.channel == SmartResponseChannel.IN_APP) {
				throw new IllegalStateException("SmartResponse escalation rules require a supported severity and channel");
			}
			requirePositive(rule.after, "escalation delay");
			String signature = rule.severity + ":" + rule.channel + ":" + rule.after;
			if (!uniqueRules.add(signature)) {
				throw new IllegalStateException("SmartResponse escalation rules must be unique");
			}
		}
	}

	private static void requirePositive(Duration duration, String name) {
		if (duration == null || duration.isZero() || duration.isNegative()) {
			throw new IllegalStateException("SmartResponse " + name + " must be positive");
		}
	}

	public Duration getDispatchInterval() {
		return dispatchInterval;
	}

	public void setDispatchInterval(Duration dispatchInterval) {
		this.dispatchInterval = dispatchInterval;
	}

	public Duration getProviderUnavailableRetryDelay() {
		return providerUnavailableRetryDelay;
	}

	public void setProviderUnavailableRetryDelay(Duration providerUnavailableRetryDelay) {
		this.providerUnavailableRetryDelay = providerUnavailableRetryDelay;
	}

	public Duration getRetryInitialDelay() {
		return retryInitialDelay;
	}

	public void setRetryInitialDelay(Duration retryInitialDelay) {
		this.retryInitialDelay = retryInitialDelay;
	}

	public Duration getRetryMaximumDelay() {
		return retryMaximumDelay;
	}

	public void setRetryMaximumDelay(Duration retryMaximumDelay) {
		this.retryMaximumDelay = retryMaximumDelay;
	}

	public Duration getAttemptLease() {
		return attemptLease;
	}

	public void setAttemptLease(Duration attemptLease) {
		this.attemptLease = attemptLease;
	}

	public int getMaximumAttempts() {
		return maximumAttempts;
	}

	public void setMaximumAttempts(int maximumAttempts) {
		this.maximumAttempts = maximumAttempts;
	}

	public List<EscalationRule> getEscalationRules() {
		return escalationRules;
	}

	public void setEscalationRules(List<EscalationRule> escalationRules) {
		this.escalationRules = escalationRules == null ? new ArrayList<>() : new ArrayList<>(escalationRules);
	}

	public static class EscalationRule {

		private String severity;
		private Duration after;
		private SmartResponseChannel channel;

		public EscalationRule() {
		}

		public EscalationRule(String severity, Duration after, SmartResponseChannel channel) {
			this.severity = severity;
			this.after = after;
			this.channel = channel;
		}

		public String getSeverity() {
			return severity;
		}

		public void setSeverity(String severity) {
			this.severity = severity;
		}

		public Duration getAfter() {
			return after;
		}

		public void setAfter(Duration after) {
			this.after = after;
		}

		public SmartResponseChannel getChannel() {
			return channel;
		}

		public void setChannel(SmartResponseChannel channel) {
			this.channel = channel;
		}
	}
}
