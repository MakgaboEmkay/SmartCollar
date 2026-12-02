package za.co.smartcollar.api.security;

import java.io.IOException;
import java.util.List;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpHeaders;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.web.filter.OncePerRequestFilter;
import za.co.smartcollar.api.device.DeviceCredentialService;
import za.co.smartcollar.api.device.DevicePrincipal;

public class DeviceCredentialAuthenticationFilter extends OncePerRequestFilter {

	private final DeviceCredentialService credentialService;
	private final AuthenticationEntryPoint authenticationEntryPoint;

	public DeviceCredentialAuthenticationFilter(
			DeviceCredentialService credentialService,
			AuthenticationEntryPoint authenticationEntryPoint) {
		this.credentialService = credentialService;
		this.authenticationEntryPoint = authenticationEntryPoint;
	}

	@Override
	protected void doFilterInternal(
			HttpServletRequest request,
			HttpServletResponse response,
			FilterChain filterChain) throws ServletException, IOException {
		DevicePrincipal principal;
		try {
			principal = credentialService.authenticate(request.getHeader(HttpHeaders.AUTHORIZATION));
		} catch (BadCredentialsException exception) {
			authenticationEntryPoint.commence(request, response, exception);
			return;
		}

		SecurityContext context = SecurityContextHolder.createEmptyContext();
		context.setAuthentication(UsernamePasswordAuthenticationToken.authenticated(
				principal, null, List.of(new SimpleGrantedAuthority("ROLE_DEVICE"))));
		SecurityContextHolder.setContext(context);
		try {
			filterChain.doFilter(request, response);
		} finally {
			SecurityContextHolder.clearContext();
		}
	}
}
