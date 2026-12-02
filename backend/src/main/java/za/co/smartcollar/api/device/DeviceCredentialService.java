package za.co.smartcollar.api.device;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Arrays;
import java.util.Base64;
import java.util.Set;
import java.util.UUID;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.device.dto.DeviceCredentialProvisionResponse;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.entity.DeviceCredential;
import za.co.smartcollar.api.repository.CollarRepository;
import za.co.smartcollar.api.repository.DeviceCredentialRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.FarmRole;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class DeviceCredentialService {

	private static final int SECRET_LENGTH_BYTES = 32;
	private static final byte[] DUMMY_HASH = new byte[SECRET_LENGTH_BYTES];
	private static final SecureRandom SECURE_RANDOM = new SecureRandom();
	private static final Set<FarmRole> CREDENTIAL_MANAGERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN);

	private final FarmAuthorizationService authorizationService;
	private final CollarRepository collarRepository;
	private final DeviceCredentialRepository credentialRepository;

	public DeviceCredentialService(
			FarmAuthorizationService authorizationService,
			CollarRepository collarRepository,
			DeviceCredentialRepository credentialRepository) {
		this.authorizationService = authorizationService;
		this.collarRepository = collarRepository;
		this.credentialRepository = credentialRepository;
	}

	@Transactional
	public DeviceCredentialProvisionResponse provision(
			Long userId,
			Long farmId,
			Long collarId,
			Instant expiresAt,
			String rotateCredentialId) {
		authorizationService.requireRole(userId, farmId, CREDENTIAL_MANAGERS);
		Collar collar = collarRepository.findByIdAndFarm_IdForUpdate(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
		if (!collar.isActive()) {
			throw new ResourceConflictException("Device credentials cannot be issued for an inactive collar");
		}

		Instant now = Instant.now();
		if (expiresAt != null && !expiresAt.isAfter(now)) {
			throw new IllegalArgumentException("Credential expiry must be in the future");
		}

		DeviceCredential credentialToRotate = rotateCredentialId == null
				? null
				: findCredentialForCollarForUpdate(rotateCredentialId, collarId, farmId);
		byte[] secretBytes = new byte[SECRET_LENGTH_BYTES];
		SECURE_RANDOM.nextBytes(secretBytes);
		String secret = Base64.getUrlEncoder().withoutPadding().encodeToString(secretBytes);
		byte[] credentialHash = hashSecret(secretBytes);
		Arrays.fill(secretBytes, (byte) 0);

		String credentialId = UUID.randomUUID().toString();
		DeviceCredential newCredential = new DeviceCredential(
				credentialId, collarId, farmId, credentialHash, expiresAt);
		Arrays.fill(credentialHash, (byte) 0);
		credentialRepository.saveAndFlush(newCredential);
		if (credentialToRotate != null) {
			credentialToRotate.revoke(now);
		}

		return new DeviceCredentialProvisionResponse(
				credentialId, credentialId + "." + secret, expiresAt);
	}

	@Transactional
	public void revoke(Long userId, Long farmId, Long collarId, String credentialId) {
		authorizationService.requireRole(userId, farmId, CREDENTIAL_MANAGERS);
		collarRepository.findByIdAndFarm_Id(collarId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Collar not found in this farm"));
		DeviceCredential credential = findCredentialForCollarForUpdate(credentialId, collarId, farmId);
		credential.revoke(Instant.now());
	}

	@Transactional
	public DevicePrincipal authenticate(String authorizationHeader) {
		CredentialParts parts = parseAuthorizationHeader(authorizationHeader);
		byte[] presentedHash = hashSecret(parts.secretBytes());
		try {
			DeviceCredential credential = credentialRepository
					.findByCredentialIdForUpdate(parts.credentialId())
					.orElse(null);
			boolean hashMatches = credential == null
					? MessageDigest.isEqual(presentedHash, DUMMY_HASH)
					: credential.matchesHash(presentedHash);
			if (credential == null || !hashMatches) {
				throw invalidCredential();
			}

			Instant now = Instant.now();
			if (credential.getRevokedAt() != null
					|| (credential.getExpiresAt() != null && !credential.getExpiresAt().isAfter(now))) {
				throw invalidCredential();
			}

			Collar collar = collarRepository
					.findByIdAndFarm_Id(credential.getCollarId(), credential.getFarmId())
					.orElse(null);
			if (collar == null || !collar.isActive()) {
				throw invalidCredential();
			}

			credential.markUsed(now);
			return new DevicePrincipal(
					credential.getCredentialId(), credential.getCollarId(), credential.getFarmId());
		} finally {
			Arrays.fill(parts.secretBytes(), (byte) 0);
			Arrays.fill(presentedHash, (byte) 0);
		}
	}

	private DeviceCredential findCredentialForCollarForUpdate(
			String credentialId, Long collarId, Long farmId) {
		DeviceCredential credential = credentialRepository.findByCredentialIdForUpdate(credentialId)
				.orElseThrow(() -> new ResourceNotFoundException("Device credential not found"));
		if (!credential.getCollarId().equals(collarId) || !credential.getFarmId().equals(farmId)) {
			throw new ResourceNotFoundException("Device credential not found");
		}
		return credential;
	}

	private CredentialParts parseAuthorizationHeader(String authorizationHeader) {
		if (authorizationHeader == null || !authorizationHeader.startsWith("Device ")) {
			throw invalidCredential();
		}
		String value = authorizationHeader.substring("Device ".length());
		int separator = value.indexOf('.');
		if (separator <= 0 || separator != value.lastIndexOf('.')) {
			throw invalidCredential();
		}

		String credentialId = value.substring(0, separator);
		try {
			UUID parsedId = UUID.fromString(credentialId);
			if (!parsedId.toString().equalsIgnoreCase(credentialId)) {
				throw invalidCredential();
			}
			String encodedSecret = value.substring(separator + 1);
			byte[] secretBytes = Base64.getUrlDecoder().decode(encodedSecret);
			if (secretBytes.length != SECRET_LENGTH_BYTES
					|| !Base64.getUrlEncoder().withoutPadding().encodeToString(secretBytes).equals(encodedSecret)) {
				Arrays.fill(secretBytes, (byte) 0);
				throw invalidCredential();
			}
			return new CredentialParts(parsedId.toString(), secretBytes);
		} catch (IllegalArgumentException exception) {
			throw invalidCredential();
		}
	}

	private byte[] hashSecret(byte[] secretBytes) {
		try {
			return MessageDigest.getInstance("SHA-256").digest(secretBytes);
		} catch (NoSuchAlgorithmException exception) {
			throw new IllegalStateException("SHA-256 is required for device credentials", exception);
		}
	}

	private BadCredentialsException invalidCredential() {
		return new BadCredentialsException("Invalid device credential");
	}

	private record CredentialParts(String credentialId, byte[] secretBytes) {
	}
}
