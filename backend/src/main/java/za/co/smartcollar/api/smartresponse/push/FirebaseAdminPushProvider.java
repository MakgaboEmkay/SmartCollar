package za.co.smartcollar.api.smartresponse.push;

import com.google.api.core.ApiFuture;
import com.google.firebase.messaging.AndroidConfig;
import com.google.firebase.messaging.ApnsConfig;
import com.google.firebase.messaging.Aps;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.Notification;
import com.google.firebase.messaging.WebpushConfig;
import com.google.firebase.messaging.WebpushNotification;
import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "smartcollar.fcm.firebase-admin-enabled", havingValue = "true")
public class FirebaseAdminPushProvider implements SmartResponsePushProvider {

	private static final String TITLE = "SmartCollar alert";
	private static final String BODY = "A farm alert needs attention. Open SmartCollar to review.";

	private final FirebaseMessaging firebaseMessaging;
	private final FcmProperties properties;

	public FirebaseAdminPushProvider(FirebaseMessaging firebaseMessaging, FcmProperties properties) {
		this.firebaseMessaging = firebaseMessaging;
		this.properties = properties;
	}

	@Override
	public FcmPushResult send(FcmPushMessage push, FcmPlatform platform, String fid) {
		String collapseId = "smartresponse-" + push.notificationId();
		Message.Builder message = Message.builder()
				.setFid(fid)
				.setNotification(Notification.builder().setTitle(TITLE).setBody(BODY).build())
				.putAllData(Map.of(
						"notificationId", push.notificationId().toString(),
						"farmId", push.farmId().toString(),
						"alertId", push.alertId().toString()));

		switch (platform) {
			case ANDROID -> message.setAndroidConfig(AndroidConfig.builder()
					.setPriority(AndroidConfig.Priority.HIGH)
					.setCollapseKey(collapseId)
					.setTtl(TimeUnit.DAYS.toMillis(1))
					.build());
			case IOS -> message.setApnsConfig(ApnsConfig.builder()
					.putHeader("apns-collapse-id", collapseId)
					.setAps(Aps.builder().setSound("default").build())
					.build());
			case WEB -> message.setWebpushConfig(WebpushConfig.builder()
					.setNotification(WebpushNotification.builder()
							.setTitle(TITLE)
							.setBody(BODY)
							.setTag(collapseId)
							.build())
					.build());
		}

		ApiFuture<String> send = firebaseMessaging.sendAsync(message.build());
		try {
			return FcmPushResult.accepted(send.get(
					properties.getSendTimeout().toMillis(),
					TimeUnit.MILLISECONDS));
		} catch (TimeoutException exception) {
			return FcmPushResult.unknown("FCM_TIMEOUT");
		} catch (InterruptedException exception) {
			Thread.currentThread().interrupt();
			return FcmPushResult.unknown("FCM_INTERRUPTED");
		} catch (ExecutionException exception) {
			Throwable cause = exception.getCause();
			return cause instanceof FirebaseMessagingException firebaseException
					? mapFailure(firebaseException)
					: FcmPushResult.unknown("FCM_UNCONFIRMED");
		}
	}

	private FcmPushResult mapFailure(FirebaseMessagingException exception) {
		MessagingErrorCode error = exception.getMessagingErrorCode();
		if (error == null) {
			return FcmPushResult.unknown("FCM_UNCLASSIFIED");
		}
		return switch (error) {
			case UNREGISTERED -> FcmPushResult.permanent("FCM_FID_INVALID", true);
			case INTERNAL, QUOTA_EXCEEDED, UNAVAILABLE ->
					FcmPushResult.retryable("FCM_TRANSIENT_FAILURE");
			case INVALID_ARGUMENT -> FcmPushResult.permanent("FCM_INVALID_MESSAGE", false);
			default -> FcmPushResult.permanent("FCM_PERMANENT_FAILURE", false);
		};
	}
}
