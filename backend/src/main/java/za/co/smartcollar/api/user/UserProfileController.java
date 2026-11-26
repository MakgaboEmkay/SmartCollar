package za.co.smartcollar.api.user;

import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.service.UserService;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.user.dto.UserProfileResponse;
import za.co.smartcollar.api.user.dto.UserProfileUpdateRequest;

@RestController
@RequestMapping("/api/users/me")
public class UserProfileController {

	private final UserService userService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public UserProfileController(UserService userService, AuthenticatedUserIdService authenticatedUserIdService) {
		this.userService = userService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public UserProfileResponse getProfile() {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return userService.findById(userId)
				.map(UserProfileResponse::from)
				.orElseThrow(() -> new ResourceNotFoundException("User not found"));
	}

	@PutMapping
	public UserProfileResponse updateProfile(@Valid @RequestBody UserProfileUpdateRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		User user = userService.updateProfile(userId, request.fullName(), request.phoneNumber());
		return UserProfileResponse.from(user);
	}
}
