package za.co.smartcollar.api.smartresponse.push;

import jakarta.annotation.PostConstruct;
import java.time.Duration;
import java.util.Base64;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "smartcollar.fcm")
public class FcmProperties {

	private boolean enabled;
	private boolean firebaseAdminEnabled;
	private String projectId = "";
	private String credentialsLocation = "";
	private String registrationTargetEncryptionKeyBase64 = "";
	private Duration sendTimeout = Duration.ofSeconds(10);
	private Duration dispatchInterval = Duration.ofSeconds(15);
	private Duration retryInitialDelay = Duration.ofSeconds(30);
	private Duration retryMaximumDelay = Duration.ofMinutes(30);
	private Duration attemptLease = Duration.ofMinutes(2);
	private int maximumAttempts = 5;

	@PostConstruct
	void validate() {
		if (!enabled && !firebaseAdminEnabled) {
			return;
		}
		if (firebaseAdminEnabled && !enabled) {
			throw new IllegalStateException("FCM device registration must be enabled when Firebase Admin is enabled");
		}
		if (firebaseAdminEnabled && projectId.isBlank()) {
			throw new IllegalStateException("A Firebase project ID is required when Firebase Admin is enabled");
		}
		if (enabled) {
			byte[] key;
			try {
				key = Base64.getDecoder().decode(registrationTargetEncryptionKeyBase64);
			} catch (IllegalArgumentException exception) {
				throw new IllegalStateException("FCM registration target encryption key must be valid Base64", exception);
			}
			if (key.length != 32) {
				throw new IllegalStateException("FCM registration target encryption key must decode to 32 bytes");
			}
		}
		requirePositive(sendTimeout, "send timeout");
		requirePositive(dispatchInterval, "dispatch interval");
		requirePositive(retryInitialDelay, "initial retry delay");
		requirePositive(retryMaximumDelay, "maximum retry delay");
		requirePositive(attemptLease, "attempt lease");
		if (retryMaximumDelay.compareTo(retryInitialDelay) < 0) {
			throw new IllegalStateException("FCM maximum retry delay must not be less than the initial delay");
		}
		if (maximumAttempts < 1 || maximumAttempts > 20) {
			throw new IllegalStateException("FCM maximum attempts must be between 1 and 20");
		}
	}

	private static void requirePositive(Duration duration, String name) {
		if (duration == null || duration.isZero() || duration.isNegative()) {
			throw new IllegalStateException("FCM " + name + " must be positive");
		}
	}

	public boolean isEnabled() {
		return enabled;
	}

	public void setEnabled(boolean enabled) {
		this.enabled = enabled;
	}

	public boolean isFirebaseAdminEnabled() {
		return firebaseAdminEnabled;
	}

	public void setFirebaseAdminEnabled(boolean firebaseAdminEnabled) {
		this.firebaseAdminEnabled = firebaseAdminEnabled;
	}

	public String getProjectId() {
		return projectId;
	}

	public void setProjectId(String projectId) {
		this.projectId = projectId == null ? "" : projectId.trim();
	}

	public String getCredentialsLocation() {
		return credentialsLocation;
	}

	public void setCredentialsLocation(String credentialsLocation) {
		this.credentialsLocation = credentialsLocation == null ? "" : credentialsLocation.trim();
	}

	public String getRegistrationTargetEncryptionKeyBase64() {
		return registrationTargetEncryptionKeyBase64;
	}

	public void setRegistrationTargetEncryptionKeyBase64(String registrationTargetEncryptionKeyBase64) {
		this.registrationTargetEncryptionKeyBase64 = registrationTargetEncryptionKeyBase64 == null
				? "" : registrationTargetEncryptionKeyBase64.trim();
	}

	public Duration getSendTimeout() {
		return sendTimeout;
	}

	public void setSendTimeout(Duration sendTimeout) {
		this.sendTimeout = sendTimeout;
	}

	public Duration getDispatchInterval() {
		return dispatchInterval;
	}

	public void setDispatchInterval(Duration dispatchInterval) {
		this.dispatchInterval = dispatchInterval;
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
}
