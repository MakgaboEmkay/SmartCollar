package za.co.smartcollar.api.auth;

import org.springframework.http.HttpStatus;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.authentication.AuthenticationCredentialsNotFoundException;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.beans.TypeMismatchException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import za.co.smartcollar.api.service.exception.FarmAccessDeniedException;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
import za.co.smartcollar.api.auth.otp.OtpConfigurationException;
import za.co.smartcollar.api.auth.otp.OtpDeliveryException;
import za.co.smartcollar.api.auth.otp.OtpRateLimitException;
import za.co.smartcollar.api.auth.otp.OtpVerificationException;

@RestControllerAdvice
public class ApiExceptionHandler {

	@ExceptionHandler(BadCredentialsException.class)
	public ResponseEntity<ProblemDetail> badCredentials() {
		return noStoreProblem(HttpStatus.UNAUTHORIZED, "Invalid email or password");
	}

	@ExceptionHandler(OtpVerificationException.class)
	public ResponseEntity<ProblemDetail> invalidOtp() {
		return noStoreProblem(HttpStatus.UNAUTHORIZED, "Verification is invalid or expired");
	}

	@ExceptionHandler(OtpRateLimitException.class)
	public ResponseEntity<ProblemDetail> otpRateLimited() {
		return noStoreProblem(HttpStatus.TOO_MANY_REQUESTS, "Too many requests. Try again later.");
	}

	@ExceptionHandler(OtpConfigurationException.class)
	public ResponseEntity<ProblemDetail> otpConfigurationFailure(OtpConfigurationException exception) {
		return noStoreProblem(HttpStatus.SERVICE_UNAVAILABLE, exception.getMessage());
	}

	@ExceptionHandler(OtpDeliveryException.class)
	public ResponseEntity<ProblemDetail> otpDeliveryFailure() {
		return noStoreProblem(HttpStatus.SERVICE_UNAVAILABLE, "Email delivery failed. Please try again later.");
	}

	@ExceptionHandler(AuthenticationCredentialsNotFoundException.class)
	public ResponseEntity<ProblemDetail> missingAuthentication() {
		return problem(HttpStatus.UNAUTHORIZED, "Authentication is required");
	}

	@ExceptionHandler(FarmAccessDeniedException.class)
	public ResponseEntity<ProblemDetail> accessDenied() {
		return problem(HttpStatus.FORBIDDEN, "Access denied");
	}

	@ExceptionHandler(ResourceConflictException.class)
	public ResponseEntity<ProblemDetail> conflict() {
		return problem(HttpStatus.CONFLICT, "Request conflicts with existing data");
	}

	@ExceptionHandler(DataIntegrityViolationException.class)
	public ResponseEntity<ProblemDetail> integrityConflict() {
		return problem(HttpStatus.CONFLICT, "Request conflicts with existing data");
	}

	@ExceptionHandler(ResourceNotFoundException.class)
	public ResponseEntity<ProblemDetail> notFound() {
		return problem(HttpStatus.NOT_FOUND, "Resource not found");
	}

	@ExceptionHandler(IllegalArgumentException.class)
	public ResponseEntity<ProblemDetail> invalidRequest() {
		return problem(HttpStatus.BAD_REQUEST, "Request is invalid");
	}

	@ExceptionHandler({HttpMessageNotReadableException.class})
	public ResponseEntity<ProblemDetail> malformedRequest() {
		return problem(HttpStatus.BAD_REQUEST, "Request body is invalid");
	}

	@ExceptionHandler({TypeMismatchException.class, MissingServletRequestParameterException.class})
	public ResponseEntity<ProblemDetail> invalidParameter() {
		return problem(HttpStatus.BAD_REQUEST, "Request parameter is invalid");
	}

	@ExceptionHandler(MethodArgumentNotValidException.class)
	public ResponseEntity<ProblemDetail> validationFailure(MethodArgumentNotValidException exception) {
		ProblemDetail body = ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, "Request validation failed");
		body.setProperty("errors", exception.getBindingResult().getFieldErrors().stream()
				.map(error -> error.getField() + ": " + error.getDefaultMessage())
				.distinct()
				.sorted()
				.toList());
		return ResponseEntity.badRequest().body(body);
	}

	private ResponseEntity<ProblemDetail> problem(HttpStatus status, String detail) {
		return ResponseEntity.status(status).body(ProblemDetail.forStatusAndDetail(status, detail));
	}

	private ResponseEntity<ProblemDetail> noStoreProblem(HttpStatus status, String detail) {
		return ResponseEntity.status(status)
				.header(HttpHeaders.CACHE_CONTROL, "no-store")
				.body(ProblemDetail.forStatusAndDetail(status, detail));
	}
}
