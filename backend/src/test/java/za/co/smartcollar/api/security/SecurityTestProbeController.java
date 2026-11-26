package za.co.smartcollar.api.security;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class SecurityTestProbeController {

	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SecurityTestProbeController(AuthenticatedUserIdService authenticatedUserIdService) {
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/api/test/identity")
	public Long identity(@RequestParam(required = false) Long userId) {
		return authenticatedUserIdService.requireCurrentUserId();
	}
}
