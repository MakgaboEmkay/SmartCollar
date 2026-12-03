package za.co.smartcollar.api.smartresponse.push;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.Arrays;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;
import za.co.smartcollar.api.repository.FcmDeviceRegistrationRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceRegistrationRequest;
import za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceRegistrationResponse;

@Service
public class FcmDeviceRegistrationService {

	private final FcmDeviceRegistrationRepository repository;
	private final FcmRegistrationTargetCipher registrationTargetCipher;
	private final FcmProperties properties;
	private final SmartResponsePushOutboxService pushOutboxService;

	public FcmDeviceRegistrationService(
			FcmDeviceRegistrationRepository repository,
			FcmRegistrationTargetCipher registrationTargetCipher,
			FcmProperties properties,
			SmartResponsePushOutboxService pushOutboxService) {
		this.repository = repository;
		this.registrationTargetCipher = registrationTargetCipher;
		this.properties = properties;
		this.pushOutboxService = pushOutboxService;
	}

	@Transactional
	public FcmDeviceRegistrationResponse register(Long userId, FcmDeviceRegistrationRequest request) {
		requireEnabled();
		byte[] registrationTargetHash = hash(request.fid());
		FcmDeviceRegistration targetOwner = repository
				.findByRegistrationTargetHashForUpdate(registrationTargetHash)
				.orElse(null);
		if (targetOwner != null
				&& (!targetOwner.getUserId().equals(userId)
						|| !targetOwner.getInstallationId().equals(request.installationId()))) {
			throw new ResourceConflictException(
					"This Firebase installation is already registered to another device.");
		}

		Instant now = Instant.now();
		FcmDeviceRegistration registration = repository
				.findByUserIdAndInstallationIdForUpdate(userId, request.installationId())
				.map(existing -> {
					existing.register(
							request.platform(),
							registrationTargetCipher.encrypt(request.fid()),
							registrationTargetHash,
							now);
					return existing;
				})
				.orElseGet(() -> new FcmDeviceRegistration(
						userId,
						request.installationId(),
						request.platform(),
						registrationTargetCipher.encrypt(request.fid()),
						registrationTargetHash,
						now));
		FcmDeviceRegistration saved = repository.saveAndFlush(registration);
		pushOutboxService.enqueuePendingForUser(userId);
		return FcmDeviceRegistrationResponse.from(saved);
	}

	@Transactional
	public void deactivate(Long userId, Long deviceId) {
		requireEnabled();
		FcmDeviceRegistration device = repository.findByDeviceIdAndUserIdForUpdate(deviceId, userId)
				.orElseThrow(() -> new ResourceNotFoundException("Notification device not found"));
		if (device.isActive()) {
			device.deactivate(Instant.now());
			repository.saveAndFlush(device);
		}
	}

	@Transactional
	public void deactivateInvalidToken(Long deviceId) {
		repository.findByIdForUpdate(deviceId)
				.filter(FcmDeviceRegistration::isActive)
				.ifPresent(device -> {
					device.deactivate(Instant.now());
					repository.saveAndFlush(device);
				});
	}

	private void requireEnabled() {
		if (!properties.isEnabled()) {
			throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Push notifications are not configured");
		}
	}

	private static byte[] hash(String registrationTarget) {
		try {
			return MessageDigest.getInstance("SHA-256")
					.digest(registrationTarget.getBytes(StandardCharsets.UTF_8));
		} catch (NoSuchAlgorithmException exception) {
			throw new IllegalStateException("SHA-256 is unavailable", exception);
		}
	}
}
