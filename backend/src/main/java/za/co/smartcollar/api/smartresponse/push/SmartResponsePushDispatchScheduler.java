package za.co.smartcollar.api.smartresponse.push;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "smartcollar.fcm.enabled", havingValue = "true")
public class SmartResponsePushDispatchScheduler {

	private final SmartResponsePushDispatchService dispatchService;

	public SmartResponsePushDispatchScheduler(SmartResponsePushDispatchService dispatchService) {
		this.dispatchService = dispatchService;
	}

	@Scheduled(fixedDelayString = "${smartcollar.fcm.dispatch-interval:PT15S}")
	public void dispatchDueDeliveries() {
		dispatchService.dispatchDueDeliveries();
	}
}
