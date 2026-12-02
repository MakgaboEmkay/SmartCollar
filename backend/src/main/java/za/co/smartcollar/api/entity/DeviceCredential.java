package za.co.smartcollar.api.entity;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.security.MessageDigest;
import java.time.Instant;

@Entity
@Table(name = "device_credentials")
public class DeviceCredential {

	@Id
	@Column(name = "credential_id", nullable = false, length = 36)
	private String credentialId;

	@Column(name = "collar_id", nullable = false)
	private Long collarId;

	@Column(name = "farm_id", nullable = false)
	private Long farmId;

	@JsonIgnore
	@Column(name = "credential_hash", nullable = false, columnDefinition = "BINARY(32)")
	private byte[] credentialHash;

	@Column(name = "created_at", nullable = false, insertable = false, updatable = false)
	private Instant createdAt;

	@Column(name = "expires_at")
	private Instant expiresAt;

	@Column(name = "revoked_at")
	private Instant revokedAt;

	@Column(name = "last_used_at")
	private Instant lastUsedAt;

	protected DeviceCredential() {
	}

	public DeviceCredential(
			String credentialId, Long collarId, Long farmId, byte[] credentialHash, Instant expiresAt) {
		this.credentialId = credentialId;
		this.collarId = collarId;
		this.farmId = farmId;
		this.credentialHash = credentialHash.clone();
		this.expiresAt = expiresAt;
	}

	public String getCredentialId() {
		return credentialId;
	}

	public Long getCollarId() {
		return collarId;
	}

	public Long getFarmId() {
		return farmId;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getExpiresAt() {
		return expiresAt;
	}

	public Instant getRevokedAt() {
		return revokedAt;
	}

	public Instant getLastUsedAt() {
		return lastUsedAt;
	}

	public boolean matchesHash(byte[] candidateHash) {
		return MessageDigest.isEqual(credentialHash, candidateHash);
	}

	public void markUsed(Instant usedAt) {
		lastUsedAt = usedAt;
	}

	public void revoke(Instant revokedAt) {
		if (this.revokedAt == null) {
			this.revokedAt = revokedAt;
		}
	}
}
