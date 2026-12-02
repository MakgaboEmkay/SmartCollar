package za.co.smartcollar.api.smartresponse;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class SmartResponseDispatchService {

	private final SmartResponseDispatchQueueService queueService;
	private final List<SmartResponseDeliveryProvider> providers;

	public SmartResponseDispatchService(
			SmartResponseDispatchQueueService queueService,
			List<SmartResponseDeliveryProvider> providers) {
		this.queueService = queueService;
		this.providers = providers;
	}

	public int dispatchDueNotifications() {
		Instant now = Instant.now();
		queueService.recoverExpiredClaims(now);
		List<Long> notificationIds = queueService.dueNotificationIds(now);
		Map<SmartResponseChannel, SmartResponseDeliveryProvider> providersByChannel =
				providers.stream().collect(Collectors.toMap(
						SmartResponseDeliveryProvider::channel,
						Function.identity(),
						(existing, duplicate) -> existing));
		int processed = 0;
		for (Long notificationId : notificationIds) {
			SmartResponseChannel channel = queueService.channel(notificationId);
			if (channel == null || channel == SmartResponseChannel.IN_APP) {
				continue;
			}
			SmartResponseDeliveryProvider provider = providersByChannel.get(channel);
			if (provider == null) {
				queueService.deferForUnavailableProvider(notificationId, now);
				processed++;
				continue;
			}
			queueService.claim(notificationId, now).ifPresent(claim -> {
				SmartResponseDeliveryResult result;
				try {
					result = provider.deliver(claim.delivery());
				} catch (SmartResponseProviderException exception) {
					queueService.complete(
							claim.notificationId(),
							claim.attemptId(),
							false,
							exception.isRetryable(),
							exception.getResultCode(),
							Instant.now());
					return;
				}
				if (result == null) {
					queueService.complete(
							claim.notificationId(),
							claim.attemptId(),
							false,
							true,
							"INVALID_PROVIDER_RESULT",
							Instant.now());
					return;
				}
				queueService.complete(
						claim.notificationId(),
						claim.attemptId(),
						result.providerConfirmedDelivery(),
						true,
						"DELIVERY_NOT_CONFIRMED",
						Instant.now());
			});
			processed++;
		}
		return processed;
	}
}
