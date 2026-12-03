package za.co.smartcollar.api.smartresponse.push;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.google.api.core.ApiFuture;
import com.google.api.core.ApiFutures;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import org.junit.jupiter.api.Test;

class FirebaseAdminPushProviderTest {

	@Test
	void reportsUnregisteredFidsAsInvalidTargets() throws Exception {
		FirebaseMessaging firebaseMessaging = mock(FirebaseMessaging.class);
		FirebaseMessagingException failure = mock(FirebaseMessagingException.class);
		when(failure.getMessagingErrorCode()).thenReturn(MessagingErrorCode.UNREGISTERED);
		when(firebaseMessaging.sendAsync(any(Message.class)))
				.thenReturn(ApiFutures.immediateFailedFuture(failure));

		FcmPushResult result = new FirebaseAdminPushProvider(
				firebaseMessaging, new FcmProperties())
				.send(new FcmPushMessage(1L, 2L, 3L), FcmPlatform.ANDROID, "test-fid");

		assertThat(result.outcome()).isEqualTo(FcmPushResult.Outcome.PERMANENT_FAILURE);
		assertThat(result.invalidToken()).isTrue();
	}

	@Test
	void retriesFirebaseInternalErrors() throws Exception {
		FirebaseMessaging firebaseMessaging = mock(FirebaseMessaging.class);
		FirebaseMessagingException failure = mock(FirebaseMessagingException.class);
		when(failure.getMessagingErrorCode()).thenReturn(MessagingErrorCode.INTERNAL);
		ApiFuture<String> future = ApiFutures.immediateFailedFuture(failure);
		when(firebaseMessaging.sendAsync(any(Message.class))).thenReturn(future);

		FcmPushResult result = new FirebaseAdminPushProvider(
				firebaseMessaging, new FcmProperties())
				.send(new FcmPushMessage(1L, 2L, 3L), FcmPlatform.ANDROID, "test-fid");

		assertThat(result.outcome()).isEqualTo(FcmPushResult.Outcome.RETRYABLE_FAILURE);
		assertThat(result.resultCode()).isEqualTo("FCM_TRANSIENT_FAILURE");
	}
}
