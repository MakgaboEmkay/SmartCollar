package za.co.smartcollar.api.herdguardian;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.herdguardian.dto.AnimalBaselineResponse;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;

@RestController
@RequestMapping("/api/farms/{farmId}/animals/{animalId}/herd-guardian")
public class AnimalBaselineController {

	private final HerdGuardianReadService readService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public AnimalBaselineController(
			HerdGuardianReadService readService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.readService = readService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/baseline")
	public ResponseEntity<AnimalBaselineResponse> baseline(
			@PathVariable Long farmId, @PathVariable Long animalId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return ResponseEntity.ok()
				.cacheControl(CacheControl.noStore())
				.body(readService.baseline(userId, farmId, animalId));
	}
}
