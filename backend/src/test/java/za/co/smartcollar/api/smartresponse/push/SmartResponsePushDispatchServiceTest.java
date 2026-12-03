package za.co.smartcollar.api.smartresponse.push;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.beans.factory.ObjectProvider;

@ExtendWith(MockitoExtension.class)
class SmartResponsePushDispatchServiceTest {

	private static final Long DELIVERY_ID = 101L;
	private static final Long ATTEMPT_ID = 202L;
	private static final Long DEVICE_ID = 303L;

	@Mock
	private SmartResponsePushQueueService queueService;

	@Mock
	private FcmDeviceRegistrationService deviceRegistrationService;

	@Mock
	private ObjectProvider<SmartResponsePushProvider> provider;

	private SmartResponsePushDispatchService service;

	@BeforeEach
	void setUp() {
		service = new SmartResponsePushDispatchService(
				queueService, deviceRegistrationService, provider);
		when(queueService.dueDeliveryIds(any())).thenReturn(List.of(DELIVERY_ID));
	}

	private void stubClaim() {
		when(queueService.claim(eq(DELIVERY_ID), any())).thenReturn(Optional.of(
				new SmartResponsePushClaim(
						DELIVERY_ID,
						ATTEMPT_ID,
						DEVICE_ID,
						FcmPlatform.ANDROID,
						"decrypted-fid",
						new FcmPushMessage(55L, 7L, 8L))));
	}

	@Test
	void recordsProviderAcceptanceAsSubmittedNotReceived() {
		stubClaim();
		when(provider.getIfAvailable()).thenReturn((message, platform, fid) ->
				FcmPushResult.accepted("projects/test/messages/1"));

		service.dispatchDueDeliveries();

		verify(queueService).complete(
				eq(DELIVERY_ID),
				eq(ATTEMPT_ID),
				org.mockito.ArgumentMatchers.argThat(result ->
						result.outcome() == FcmPushResult.Outcome.ACCEPTED
								&& result.providerMessageId().equals("projects/test/messages/1")),
				any());
		verify(deviceRegistrationService, never()).deactivateInvalidToken(any());
	}

	@Test
	void disablesOnlyTokensExplicitlyMarkedAsUnregistered() {
		stubClaim();
		when(provider.getIfAvailable()).thenReturn((message, platform, fid) ->
				FcmPushResult.permanent("FCM_FID_INVALID", true));

		service.dispatchDueDeliveries();

		verify(deviceRegistrationService).deactivateInvalidToken(DEVICE_ID);
		verify(queueService).complete(
				eq(DELIVERY_ID),
				eq(ATTEMPT_ID),
				org.mockito.ArgumentMatchers.argThat(FcmPushResult::invalidToken),
				any());
	}

	@Test
	void defersQueuedDeliveriesWhenTheProviderIsNotConfigured() {
		when(provider.getIfAvailable()).thenReturn(null);

		service.dispatchDueDeliveries();

		verify(queueService).deferForUnavailableProvider(eq(DELIVERY_ID), any());
		verify(queueService, never()).claim(eq(DELIVERY_ID), any());
		verify(queueService, never()).complete(any(), any(), any(), any());
	}
}
