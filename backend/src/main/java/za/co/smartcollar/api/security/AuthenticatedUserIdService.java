package za.co.smartcollar.api.security;

import org.springframework.security.authentication.AuthenticationCredentialsNotFoundException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Service;

@Service
public class AuthenticatedUserIdService {

	public Long requireCurrentUserId() {
		Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
		if (!(authentication instanceof JwtAuthenticationToken jwtAuthentication)
				|| !jwtAuthentication.isAuthenticated()) {
			throw new AuthenticationCredentialsNotFoundException("Verified JWT authentication is required");
		}
		try {
			long userId = Long.parseLong(jwtAuthentication.getToken().getSubject());
			if (userId <= 0) {
				throw new NumberFormatException("User ID must be positive");
			}
			return userId;
		} catch (NumberFormatException exception) {
			throw new AuthenticationCredentialsNotFoundException("JWT subject is not a valid user ID", exception);
		}
	}
}
