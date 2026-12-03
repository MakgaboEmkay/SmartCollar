package za.co.smartcollar.api.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import za.co.smartcollar.api.smartresponse.push.FcmPlatform;

@Entity
@Table(name = "fcm_device_registrations", uniqueConstraints = {
		@UniqueConstraint(name = "uq_fcm_device_user_installation", columnNames = { "user_id", "installation_id" }),
		@UniqueConstraint(name = "uq_fcm_device_target_hash", columnNames = { "registration_target_hash" })
}, indexes = {
		@Index(name = "idx_fcm_device_user_active", columnList = "user_id, active, last_seen_at")
})
public class FcmDeviceRegistration {

	@Id
	@GeneratedValue(strategy = GenerationType.IDENTITY)
	@Column(name = "device_id")
	private Long deviceId;

	@Column(name = "user_id", nullable = false)
	private Long userId;

	@Column(name = "installation_id", nullable = false, length = 64)
	private String installationId;

	@Enumerated(EnumType.STRING)
	@Column(name = "platform", nullable = false, length = 8)
	private FcmPlatform platform;

	@Column(name = "registration_target_ciphertext", length = 4096)
	private byte[] registrationTargetCiphertext;

	@Column(name = "registration_target_hash", length = 32)
	private byte[] registrationTargetHash;

	@Column(name = "active", nullable = false)
	private boolean active;

	@Column(name = "registered_at", nullable = false, insertable = false, updatable = false)
	private Instant registeredAt;

	@Column(name = "last_seen_at", nullable = false)
	private Instant lastSeenAt;

	@Column(name = "deactivated_at")
	private Instant deactivatedAt;

	protected FcmDeviceRegistration() {
	}

	public FcmDeviceRegistration(
			Long userId,
			String installationId,
			FcmPlatform platform,
			byte[] registrationTargetCiphertext,
			byte[] registrationTargetHash,
			Instant now) {
		this.userId = userId;
		this.installationId = installationId;
		this.platform = platform;
		this.registrationTargetCiphertext = registrationTargetCiphertext;
		this.registrationTargetHash = registrationTargetHash;
		this.active = true;
		this.lastSeenAt = now;
	}

	public Long getDeviceId() {
		return deviceId;
	}

	public Long getUserId() {
		return userId;
	}

	public String getInstallationId() {
		return installationId;
	}

	public FcmPlatform getPlatform() {
		return platform;
	}

	public byte[] getRegistrationTargetCiphertext() {
		return registrationTargetCiphertext == null ? null : registrationTargetCiphertext.clone();
	}

	public byte[] getRegistrationTargetHash() {
		return registrationTargetHash == null ? null : registrationTargetHash.clone();
	}

	public boolean isActive() {
		return active;
	}

	public Instant getRegisteredAt() {
		return registeredAt;
	}

	public Instant getLastSeenAt() {
		return lastSeenAt;
	}

	public Instant getDeactivatedAt() {
		return deactivatedAt;
	}

	public void register(
			FcmPlatform nextPlatform,
			byte[] nextRegistrationTargetCiphertext,
			byte[] nextRegistrationTargetHash,
			Instant now) {
		platform = nextPlatform;
		registrationTargetCiphertext = nextRegistrationTargetCiphertext;
		registrationTargetHash = nextRegistrationTargetHash;
		active = true;
		lastSeenAt = now;
		deactivatedAt = null;
	}

	public void deactivate(Instant now) {
		active = false;
		deactivatedAt = now;
		registrationTargetCiphertext = null;
		registrationTargetHash = null;
	}
}
