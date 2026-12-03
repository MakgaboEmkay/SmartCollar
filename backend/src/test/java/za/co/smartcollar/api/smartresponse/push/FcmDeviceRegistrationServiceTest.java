package za.co.smartcollar.api.smartresponse.push;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;
import za.co.smartcollar.api.repository.FcmDeviceRegistrationRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.smartresponse.push.dto.FcmDeviceRegistrationRequest;

@ExtendWith(MockitoExtension.class)
class FcmDeviceRegistrationServiceTest {

	private static final Long USER_ID = 12L;
	private static final String INSTALLATION_ID = "installation-a";
	private static final String FID = "private-firebase-installation-id";

	@Mock
	private FcmDeviceRegistrationRepository repository;

	@Mock
	private SmartResponsePushOutboxService pushOutboxService;

	private FcmProperties properties;
	private FcmRegistrationTargetCipher registrationTargetCipher;
	private FcmDeviceRegistrationService service;

	@BeforeEach
	void setUp() {
		properties = new FcmProperties();
		properties.setEnabled(true);
		properties.setRegistrationTargetEncryptionKeyBase64(Base64.getEncoder().encodeToString(new byte[32]));
		registrationTargetCipher = new FcmRegistrationTargetCipher(properties);
		service = new FcmDeviceRegistrationService(
				repository, 				registrationTargetCipher, properties, pushOutboxService);
	}

	@Test
	void registersEncryptedFidAndQueuesExistingNotifications() {
		when(repository.findByRegistrationTargetHashForUpdate(any(byte[].class))).thenReturn(Optional.empty());
		when(repository.findByUserIdAndInstallationIdForUpdate(USER_ID, INSTALLATION_ID))
				.thenReturn(Optional.empty());
		when(repository.saveAndFlush(any(FcmDeviceRegistration.class))).thenAnswer(invocation -> {
			FcmDeviceRegistration registration = invocation.getArgument(0);
			ReflectionTestUtils.setField(registration, "deviceId", 81L);
			return registration;
		});

		var response = service.register(USER_ID, new FcmDeviceRegistrationRequest(
				INSTALLATION_ID, FcmPlatform.ANDROID, FID));

		assertThat(response.deviceId()).isEqualTo(81L);
		assertThat(response.active()).isTrue();
		verify(pushOutboxService).enqueuePendingForUser(USER_ID);
	}

	@Test
	void rotatesTheFidForAnExistingInstallationWithoutCreatingAnotherDevice() throws Exception {
		FcmDeviceRegistration existing = new FcmDeviceRegistration(
				USER_ID,
				INSTALLATION_ID,
				FcmPlatform.ANDROID,
				registrationTargetCipher.encrypt("old-firebase-installation-id"),
				new byte[32],
				Instant.now());
		ReflectionTestUtils.setField(existing, "deviceId", 82L);
		when(repository.findByRegistrationTargetHashForUpdate(any(byte[].class)))
				.thenReturn(Optional.empty());
		when(repository.findByUserIdAndInstallationIdForUpdate(USER_ID, INSTALLATION_ID))
				.thenReturn(Optional.of(existing));
		when(repository.saveAndFlush(any(FcmDeviceRegistration.class)))
				.thenAnswer(invocation -> invocation.getArgument(0));

		var response = service.register(
				USER_ID,
				new FcmDeviceRegistrationRequest(INSTALLATION_ID, FcmPlatform.ANDROID, "rotated-fid"));

		assertThat(response.deviceId()).isEqualTo(82L);
		assertThat(registrationTargetCipher.decrypt(existing.getRegistrationTargetCiphertext()))
				.isEqualTo("rotated-fid");
		assertThat(existing.getRegistrationTargetHash()).isEqualTo(
				MessageDigest.getInstance("SHA-256")
						.digest("rotated-fid".getBytes(StandardCharsets.UTF_8)));
		verify(pushOutboxService).enqueuePendingForUser(USER_ID);
	}

	@Test
	void rejectsFidAlreadyBoundToAnotherUserOrInstallation() {
		FcmDeviceRegistration targetOwner = new FcmDeviceRegistration(
				99L,
				"another-installation",
				FcmPlatform.WEB,
				registrationTargetCipher.encrypt(FID),
				new byte[32],
				Instant.now());
		when(repository.findByRegistrationTargetHashForUpdate(any(byte[].class)))
				.thenReturn(Optional.of(targetOwner));

		assertThatThrownBy(() -> service.register(
				USER_ID,
				new FcmDeviceRegistrationRequest(INSTALLATION_ID, FcmPlatform.ANDROID, FID)))
				.isInstanceOf(ResourceConflictException.class);
		verify(repository, never()).saveAndFlush(any());
		verify(pushOutboxService, never()).enqueuePendingForUser(anyLong());
	}

	@Test
	void bindsTargetLookupToTheSuppliedFidDigest() {
		when(repository.findByRegistrationTargetHashForUpdate(any(byte[].class))).thenReturn(Optional.empty());
		when(repository.findByUserIdAndInstallationIdForUpdate(eq(USER_ID), eq(INSTALLATION_ID)))
				.thenReturn(Optional.empty());
		when(repository.saveAndFlush(any(FcmDeviceRegistration.class)))
				.thenAnswer(invocation -> invocation.getArgument(0));

		service.register(USER_ID, new FcmDeviceRegistrationRequest(
				INSTALLATION_ID, FcmPlatform.ANDROID, FID));

		verify(repository).findByRegistrationTargetHashForUpdate(org.mockito.ArgumentMatchers.argThat(
				digest -> digest != null && digest.length == 32));
	}

	@Test
	void deactivatesInvalidFidsAndPurgesTheirStoredMaterial() {
		FcmDeviceRegistration device = new FcmDeviceRegistration(
				USER_ID,
				INSTALLATION_ID,
				FcmPlatform.ANDROID,
				registrationTargetCipher.encrypt(FID),
				new byte[32],
				Instant.now());
		ReflectionTestUtils.setField(device, "deviceId", 83L);
		when(repository.findByIdForUpdate(83L)).thenReturn(Optional.of(device));

		service.deactivateInvalidToken(83L);

		assertThat(device.isActive()).isFalse();
		assertThat(device.getRegistrationTargetCiphertext()).isNull();
		assertThat(device.getRegistrationTargetHash()).isNull();
		verify(repository).saveAndFlush(device);
	}
}
