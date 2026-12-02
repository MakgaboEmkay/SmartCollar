package za.co.smartcollar.api.smartresponse;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(
		name = "smartcollar.smart-response.scheduler.enabled",
		havingValue = "true",
		matchIfMissing = true)
public class SmartResponseDispatchScheduler {

	private final SmartResponseDispatchService dispatchService;

	public SmartResponseDispatchScheduler(SmartResponseDispatchService dispatchService) {
		this.dispatchService = dispatchService;
	}

	@Scheduled(fixedDelayString = "${smartcollar.smart-response.dispatch-interval:PT15S}")
	public void dispatchDueNotifications() {
		dispatchService.dispatchDueNotifications();
	}
}
