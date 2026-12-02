package za.co.smartcollar.api.security;

import java.util.Arrays;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.annotation.Order;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.authentication.AnonymousAuthenticationFilter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import za.co.smartcollar.api.device.DeviceCredentialService;

@Configuration
public class SecurityConfiguration {

	@Bean
	@Order(1)
	SecurityFilterChain deviceSecurityFilterChain(
			HttpSecurity http,
			DeviceCredentialService credentialService,
			DeviceAuthenticationEntryPoint deviceAuthenticationEntryPoint,
			ApiSecurityExceptionHandler apiSecurityExceptionHandler) throws Exception {
		DeviceCredentialAuthenticationFilter deviceFilter = new DeviceCredentialAuthenticationFilter(
				credentialService, deviceAuthenticationEntryPoint);
		http
				.securityMatcher("/api/device/**")
				.csrf(csrf -> csrf.disable())
				.cors(cors -> {})
				.sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
				.exceptionHandling(exceptions -> exceptions
						.authenticationEntryPoint(deviceAuthenticationEntryPoint)
						.accessDeniedHandler(apiSecurityExceptionHandler))
				.authorizeHttpRequests(authorize -> authorize.anyRequest().authenticated())
				.addFilterBefore(deviceFilter, AnonymousAuthenticationFilter.class);
		return http.build();
	}

	@Bean
	PasswordEncoder passwordEncoder() {
		return new BCryptPasswordEncoder(12);
	}

	@Bean
	@Order(2)
	SecurityFilterChain securityFilterChain(
			HttpSecurity http,
			ApiSecurityExceptionHandler apiSecurityExceptionHandler) throws Exception {
		http
				.csrf(csrf -> csrf.disable())
				.cors(cors -> {})
				.sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
				.authorizeHttpRequests(authorize -> authorize
						.requestMatchers(
								"/api/auth/register",
								"/api/auth/login",
								"/api/auth/verify-otp",
								"/api/auth/resend-otp",
								"/api/auth/forgot-password",
								"/api/auth/verify-password-reset-otp",
								"/api/auth/reset-password").permitAll()
						.requestMatchers("/actuator/health", "/actuator/health/**").permitAll()
						.anyRequest().authenticated())
				.exceptionHandling(exceptions -> exceptions
						.authenticationEntryPoint(apiSecurityExceptionHandler)
						.accessDeniedHandler(apiSecurityExceptionHandler))
				.oauth2ResourceServer(resourceServer -> resourceServer.jwt(jwt -> {}));
		return http.build();
	}

	@Bean
	CorsConfigurationSource corsConfigurationSource(
			@Value("${smartcollar.security.cors.allowed-origins:}") String configuredOrigins) {
		List<String> allowedOrigins = Arrays.stream(configuredOrigins.split(","))
				.map(String::trim)
				.filter(origin -> !origin.isEmpty())
				.toList();
		CorsConfiguration configuration = new CorsConfiguration();
		configuration.setAllowedOrigins(allowedOrigins);
		configuration.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
		configuration.setAllowedHeaders(List.of("Authorization", "Content-Type"));
		configuration.setAllowCredentials(false);
		configuration.setMaxAge(3600L);

		UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
		source.registerCorsConfiguration("/**", configuration);
		return source;
	}
}
