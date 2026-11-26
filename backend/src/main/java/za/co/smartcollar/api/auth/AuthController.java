package za.co.smartcollar.api.auth;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.auth.dto.LoginRequest;
import za.co.smartcollar.api.auth.dto.LoginResponse;
import za.co.smartcollar.api.auth.dto.RegistrationRequest;
import za.co.smartcollar.api.auth.dto.UserResponse;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

	private final AuthenticationService authenticationService;

	public AuthController(AuthenticationService authenticationService) {
		this.authenticationService = authenticationService;
	}

	@PostMapping("/register")
	public ResponseEntity<UserResponse> register(@Valid @RequestBody RegistrationRequest request) {
		UserResponse user = authenticationService.register(
				request.getEmail(), request.getPassword(), request.getFullName(), request.getPhoneNumber());
		return ResponseEntity.status(HttpStatus.CREATED).body(user);
	}

	@PostMapping("/login")
	public LoginResponse login(@Valid @RequestBody LoginRequest request) {
		return authenticationService.login(request.email(), request.password());
	}
}
