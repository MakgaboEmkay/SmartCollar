package za.co.smartcollar.api.smartresponse.push;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import za.co.smartcollar.api.entity.SmartResponsePushAttempt;
import za.co.smartcollar.api.entity.SmartResponsePushDelivery;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FcmDeviceRegistrationRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.SmartResponseNotificationRepository;
import za.co.smartcollar.api.repository.SmartResponsePushAttemptRepository;
import za.co.smartcollar.api.repository.SmartResponsePushDeliveryRepository;

@ExtendWith(MockitoExtension.class)
class SmartResponsePushQueueServiceTest {

	private static final Long DELIVERY_ID = 41L;
	private static final Long ATTEMPT_ID = 51L;

	@Mock
	private SmartResponsePushDeliveryRepository deliveryRepository;

	@Mock
	private SmartResponsePushAttemptRepository attemptRepository;

	@Mock
	private SmartResponseNotificationRepository notificationRepository;

	@Mock
	private FcmDeviceRegistrationRepository deviceRepository;

	@Mock
	private HerdGuardianAlertRepository alertRepository;

	@Mock
	private FarmMemberRepository farmMemberRepository;

	@Mock
	private FcmRegistrationTargetCipher registrationTargetCipher;

	@Mock
	private SmartResponsePushOutboxService pushOutboxService;

	@Mock
	private EntityManager entityManager;

	private FcmProperties properties;
	private SmartResponsePushQueueService service;

	@BeforeEach
	void setUp() {
		properties = new FcmProperties();
		service = new SmartResponsePushQueueService(
				deliveryRepository,
				attemptRepository,
				notificationRepository,
				deviceRepository,
				alertRepository,
				farmMemberRepository,
				registrationTargetCipher,
				properties,
				pushOutboxService,
				entityManager);
	}

	@Test
	void schedulesRetryableFailuresWithBackoffAndRecordsTheAttempt() {
		Instant now = Instant.parse("2026-12-03T08:00:00Z");
		SmartResponsePushDelivery delivery = new SmartResponsePushDelivery(
				21L, 33L, "notification:21:FCM:33", now);
		delivery.claim(now.plus(properties.getAttemptLease()));
		SmartResponsePushAttempt attempt = new SmartResponsePushAttempt(DELIVERY_ID, 1, now);
		when(deliveryRepository.findByIdForUpdate(DELIVERY_ID)).thenReturn(Optional.of(delivery));
		when(attemptRepository.findByPushAttemptIdAndPushDeliveryId(ATTEMPT_ID, DELIVERY_ID))
				.thenReturn(Optional.of(attempt));

		service.complete(
				DELIVERY_ID,
				ATTEMPT_ID,
				FcmPushResult.retryable("FCM_TRANSIENT_FAILURE"),
				now.plusSeconds(1));

		assertThat(delivery.getStatus()).isEqualTo(PushDeliveryStatus.QUEUED);
		assertThat(delivery.getAttemptCount()).isEqualTo(1);
		assertThat(delivery.getNextAttemptAt()).isEqualTo(now.plusSeconds(31));
		assertThat(attempt.getOutcome()).isEqualTo(PushAttemptOutcome.RETRYABLE_FAILURE);
		assertThat(attempt.getResultCode()).isEqualTo("FCM_TRANSIENT_FAILURE");
		verify(deliveryRepository).saveAndFlush(delivery);
	}

	@Test
	void stopsRetryingAfterTheConfiguredMaximumAttempts() {
		Instant now = Instant.parse("2026-12-03T08:00:00Z");
		SmartResponsePushDelivery delivery = new SmartResponsePushDelivery(
				21L, 33L, "notification:21:FCM:33", now);
		for (int attemptNumber = 0; attemptNumber < properties.getMaximumAttempts(); attemptNumber++) {
			delivery.claim(now.plus(properties.getAttemptLease()));
		}
		SmartResponsePushAttempt attempt = new SmartResponsePushAttempt(
				DELIVERY_ID, properties.getMaximumAttempts(), now);
		when(deliveryRepository.findByIdForUpdate(DELIVERY_ID)).thenReturn(Optional.of(delivery));
		when(attemptRepository.findByPushAttemptIdAndPushDeliveryId(eq(ATTEMPT_ID), eq(DELIVERY_ID)))
				.thenReturn(Optional.of(attempt));

		service.complete(
				DELIVERY_ID,
				ATTEMPT_ID,
				FcmPushResult.retryable("FCM_TRANSIENT_FAILURE"),
				now.plusSeconds(1));

		assertThat(delivery.getStatus()).isEqualTo(PushDeliveryStatus.FAILED);
		assertThat(attempt.getOutcome()).isEqualTo(PushAttemptOutcome.RETRYABLE_FAILURE);
		verify(deliveryRepository).saveAndFlush(delivery);
	}
}
