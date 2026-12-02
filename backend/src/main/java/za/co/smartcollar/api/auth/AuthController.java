package za.co.smartcollar.api.auth;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import jakarta.servlet.http.HttpServletRequest;
import za.co.smartcollar.api.auth.dto.ForgotPasswordRequest;
import za.co.smartcollar.api.auth.dto.LoginRequest;
import za.co.smartcollar.api.auth.dto.LoginResponse;
import za.co.smartcollar.api.auth.dto.OtpChallengeResponse;
import za.co.smartcollar.api.auth.dto.OtpVerificationRequest;
import za.co.smartcollar.api.auth.dto.PasswordResetOtpVerificationRequest;
import za.co.smartcollar.api.auth.dto.PasswordResetVerificationResponse;
import za.co.smartcollar.api.auth.dto.RegistrationRequest;
import za.co.smartcollar.api.auth.dto.ResetPasswordRequest;
import za.co.smartcollar.api.auth.dto.ResendOtpRequest;
import za.co.smartcollar.api.auth.dto.UserResponse;
import za.co.smartcollar.api.auth.otp.OtpChallengeIssue;
import za.co.smartcollar.api.auth.otp.OtpChallengeService;
import za.co.smartcollar.api.auth.otp.OtpDeliveryException;
import za.co.smartcollar.api.auth.otp.OtpVerificationException;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

	private final AuthenticationService authenticationService;
	private final OtpChallengeService otpChallengeService;

	public AuthController(
			AuthenticationService authenticationService,
			OtpChallengeService otpChallengeService) {
		this.authenticationService = authenticationService;
		this.otpChallengeService = otpChallengeService;
	}

	@PostMapping("/register")
	public ResponseEntity<UserResponse> register(@Valid @RequestBody RegistrationRequest request) {
		UserResponse user = authenticationService.register(
				request.getEmail(), request.getPassword(), request.getFullName(), request.getPhoneNumber());
		return ResponseEntity.status(HttpStatus.CREATED).body(user);
	}

	@PostMapping("/login")
	public ResponseEntity<OtpChallengeResponse> login(
			@Valid @RequestBody LoginRequest request,
			HttpServletRequest httpRequest) {
		OtpChallengeIssue issue = authenticationService.login(
				request.email(), request.password(), httpRequest.getRemoteAddr());
		if (issue.deliveryFailed()) {
			throw new OtpDeliveryException();
		}
		return noStore().body(issue.response());
	}

	@PostMapping("/verify-otp")
	public ResponseEntity<LoginResponse> verifyOtp(@Valid @RequestBody OtpVerificationRequest request) {
		LoginResponse response = otpChallengeService.verifyLoginOtp(request.challengeId(), request.code())
				.orElseThrow(OtpVerificationException::new);
		return noStore().body(response);
	}

	@PostMapping("/resend-otp")
	public ResponseEntity<OtpChallengeResponse> resendOtp(
			@Valid @RequestBody ResendOtpRequest request,
			HttpServletRequest httpRequest) {
		OtpChallengeIssue issue = otpChallengeService.resend(
				request.challengeId(), httpRequest.getRemoteAddr());
		if (issue.deliveryFailed()) {
			throw new OtpDeliveryException();
		}
		return noStore().body(issue.response());
	}

	@PostMapping("/forgot-password")
	public ResponseEntity<OtpChallengeResponse> forgotPassword(
			@Valid @RequestBody ForgotPasswordRequest request,
			HttpServletRequest httpRequest) {
		OtpChallengeIssue issue = otpChallengeService.requestPasswordReset(
				request.email(), httpRequest.getRemoteAddr());
		if (issue.deliveryFailed()) {
			throw new OtpDeliveryException();
		}
		return ResponseEntity.status(HttpStatus.ACCEPTED)
				.header(HttpHeaders.CACHE_CONTROL, "no-store")
				.body(issue.response());
	}

	@PostMapping("/verify-password-reset-otp")
	public ResponseEntity<PasswordResetVerificationResponse> verifyPasswordResetOtp(
			@Valid @RequestBody PasswordResetOtpVerificationRequest request) {
		PasswordResetVerificationResponse response = otpChallengeService
				.verifyPasswordResetOtp(request.challengeId(), request.code())
				.orElseThrow(OtpVerificationException::new);
		return noStore().body(response);
	}

	@PostMapping("/reset-password")
	public ResponseEntity<Void> resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
		boolean reset = otpChallengeService.resetPassword(
				request.challengeId(), request.resetToken(), request.newPassword());
		if (!reset) {
			throw new OtpVerificationException();
		}
		return ResponseEntity.noContent()
				.header(HttpHeaders.CACHE_CONTROL, "no-store")
				.build();
	}

	private ResponseEntity.BodyBuilder noStore() {
		return ResponseEntity.ok().header(HttpHeaders.CACHE_CONTROL, "no-store");
	}
}
