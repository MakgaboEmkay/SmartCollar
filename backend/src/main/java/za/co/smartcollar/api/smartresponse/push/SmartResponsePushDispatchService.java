package za.co.smartcollar.api.smartresponse.push;

import java.time.Instant;
import java.util.List;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class SmartResponsePushDispatchService {

	private final SmartResponsePushQueueService queueService;
	private final FcmDeviceRegistrationService deviceRegistrationService;
	private final ObjectProvider<SmartResponsePushProvider> provider;

	public SmartResponsePushDispatchService(
			SmartResponsePushQueueService queueService,
			FcmDeviceRegistrationService deviceRegistrationService,
			ObjectProvider<SmartResponsePushProvider> provider) {
		this.queueService = queueService;
		this.deviceRegistrationService = deviceRegistrationService;
		this.provider = provider;
	}

	public int dispatchDueDeliveries() {
		Instant now = Instant.now();
		queueService.recoverExpiredClaims(now);
		List<Long> dueIds = queueService.dueDeliveryIds(now);
		SmartResponsePushProvider activeProvider = provider.getIfAvailable();
		for (Long deliveryId : dueIds) {
			if (activeProvider == null) {
				queueService.deferForUnavailableProvider(deliveryId, now);
				continue;
			}
			queueService.claim(deliveryId, now).ifPresent(claim -> {
				FcmPushResult result = activeProvider.send(
						claim.message(), claim.platform(), claim.fid());
				if (result == null) {
					result = FcmPushResult.unknown("FCM_INVALID_RESULT");
				}
				if (result.invalidToken()) {
					deviceRegistrationService.deactivateInvalidToken(claim.deviceId());
				}
				queueService.complete(
						claim.deliveryId(), claim.attemptId(), result, Instant.now());
			});
		}
		return dueIds.size();
	}
}
