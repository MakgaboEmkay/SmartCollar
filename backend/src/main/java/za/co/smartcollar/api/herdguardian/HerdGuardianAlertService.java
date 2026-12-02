package za.co.smartcollar.api.herdguardian;

import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.HerdGuardianAlert;
import za.co.smartcollar.api.entity.HerdGuardianAlertResponse;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertResponseRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.FarmRole;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.smartresponse.SmartResponseNotificationService;

@Service
public class HerdGuardianAlertService {

	private static final Set<FarmRole> RESPONDERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF);

	private final FarmAuthorizationService authorizationService;
	private final HerdGuardianAlertRepository alertRepository;
	private final HerdGuardianAlertResponseRepository responseRepository;
	private final HerdGuardianReadService readService;
	private final EntityManager entityManager;
	private final SmartResponseNotificationService smartResponseNotificationService;

	public HerdGuardianAlertService(
			FarmAuthorizationService authorizationService,
			HerdGuardianAlertRepository alertRepository,
			HerdGuardianAlertResponseRepository responseRepository,
			HerdGuardianReadService readService,
			EntityManager entityManager,
			SmartResponseNotificationService smartResponseNotificationService) {
		this.authorizationService = authorizationService;
		this.alertRepository = alertRepository;
		this.responseRepository = responseRepository;
		this.readService = readService;
		this.entityManager = entityManager;
		this.smartResponseNotificationService = smartResponseNotificationService;
	}

	@Transactional
	public za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse acknowledge(
			Long userId, Long farmId, Long alertId, String note) {
		authorizationService.requireRole(userId, farmId, RESPONDERS);
		HerdGuardianAlert alert = requireAlert(farmId, alertId);
		if (!alert.getState().equals("ACTIVE")) {
			throw new ResourceConflictException("Only active alerts can be acknowledged");
		}
		Instant now = Instant.now();
		alert.acknowledge(now);
		alertRepository.saveAndFlush(alert);
		saveResponse(alertId, userId, "ACKNOWLEDGE", note);
		smartResponseNotificationService.cancelPendingExternalForAlert(farmId, alertId);
		entityManager.refresh(alert);
		return readService.alert(userId, farmId, alertId);
	}

	@Transactional
	public za.co.smartcollar.api.herdguardian.dto.HerdGuardianAlertResponse resolve(
			Long userId, Long farmId, Long alertId, String note) {
		authorizationService.requireRole(userId, farmId, RESPONDERS);
		HerdGuardianAlert alert = requireAlert(farmId, alertId);
		if (alert.getState().equals("RESOLVED")) {
			throw new ResourceConflictException("Alert is already resolved");
		}
		Instant now = Instant.now();
		alert.resolve(now);
		alertRepository.saveAndFlush(alert);
		saveResponse(alertId, userId, "RESOLVE", note);
		smartResponseNotificationService.cancelPendingExternalForAlert(farmId, alertId);
		entityManager.refresh(alert);
		return readService.alert(userId, farmId, alertId);
	}

	private HerdGuardianAlert requireAlert(Long farmId, Long alertId) {
		return alertRepository.findByAlertIdAndFarmIdForUpdate(alertId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Alert not found in this farm"));
	}

	private void saveResponse(Long alertId, Long userId, String action, String note) {
		String normalizedNote = StringUtils.hasText(note) ? note.trim() : null;
		HerdGuardianAlertResponse response = responseRepository.saveAndFlush(
				new HerdGuardianAlertResponse(alertId, userId, action, normalizedNote));
		entityManager.refresh(response);
	}
}
