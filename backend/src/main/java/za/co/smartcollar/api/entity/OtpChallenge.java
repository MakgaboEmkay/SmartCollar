package za.co.smartcollar.api.entity;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "auth_otp_challenges")
public class OtpChallenge {

	@Id
	@Column(name = "challenge_id", nullable = false, length = 36)
	private String challengeId;

	@ManyToOne(fetch = FetchType.LAZY, optional = false)
	@JoinColumn(name = "user_id", nullable = false)
	private User user;

	@Enumerated(EnumType.STRING)
	@Column(name = "purpose", nullable = false, length = 24)
	private OtpPurpose purpose;

	@Column(name = "otp_hash", nullable = false, columnDefinition = "BINARY(32)")
	private byte[] otpHash;

	@Column(name = "attempt_count", nullable = false)
	private int attemptCount;

	@Column(name = "created_at", nullable = false)
	private Instant createdAt;

	@Column(name = "last_sent_at", nullable = false)
	private Instant lastSentAt;

	@Column(name = "expires_at", nullable = false)
	private Instant expiresAt;

	@Column(name = "verified_at")
	private Instant verifiedAt;

	@Column(name = "invalidated_at")
	private Instant invalidatedAt;

	@Column(name = "reset_token_hash", columnDefinition = "BINARY(32)")
	private byte[] resetTokenHash;

	@Column(name = "reset_token_expires_at")
	private Instant resetTokenExpiresAt;

	protected OtpChallenge() {
	}

	public OtpChallenge(
			String challengeId,
			User user,
			OtpPurpose purpose,
			byte[] otpHash,
			Instant createdAt,
			Instant expiresAt) {
		this.challengeId = challengeId;
		this.user = user;
		this.purpose = purpose;
		this.otpHash = otpHash;
		this.createdAt = createdAt;
		this.lastSentAt = createdAt;
		this.expiresAt = expiresAt;
	}

	public String getChallengeId() {
		return challengeId;
	}

	public User getUser() {
		return user;
	}

	public OtpPurpose getPurpose() {
		return purpose;
	}

	@JsonIgnore
	public byte[] getOtpHash() {
		return otpHash.clone();
	}

	public int getAttemptCount() {
		return attemptCount;
	}

	public Instant getCreatedAt() {
		return createdAt;
	}

	public Instant getLastSentAt() {
		return lastSentAt;
	}

	public Instant getExpiresAt() {
		return expiresAt;
	}

	public Instant getVerifiedAt() {
		return verifiedAt;
	}

	public Instant getInvalidatedAt() {
		return invalidatedAt;
	}

	@JsonIgnore
	public byte[] getResetTokenHash() {
		return resetTokenHash == null ? null : resetTokenHash.clone();
	}

	public Instant getResetTokenExpiresAt() {
		return resetTokenExpiresAt;
	}

	public void recordFailedAttempt(int maxAttempts, Instant now) {
		attemptCount++;
		if (attemptCount >= maxAttempts) {
			invalidate(now);
		}
	}

	public void verify(Instant now) {
		verifiedAt = now;
		otpHash = new byte[32];
	}

	public void issueReplacementOtp(byte[] newOtpHash, Instant now, Instant newExpiresAt) {
		otpHash = newOtpHash;
		attemptCount = 0;
		lastSentAt = now;
		expiresAt = newExpiresAt;
		verifiedAt = null;
		resetTokenHash = null;
		resetTokenExpiresAt = null;
	}

	public void issueResetAuthorization(byte[] tokenHash, Instant expiresAt) {
		resetTokenHash = tokenHash;
		resetTokenExpiresAt = expiresAt;
	}

	public void consumeResetAuthorization(Instant now) {
		resetTokenHash = null;
		resetTokenExpiresAt = null;
		invalidate(now);
	}

	public void invalidate(Instant now) {
		invalidatedAt = now;
		resetTokenHash = null;
		resetTokenExpiresAt = null;
	}
}
