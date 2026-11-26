package za.co.smartcollar.api.security;

import java.time.Duration;
import java.time.Instant;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.stereotype.Service;
import za.co.smartcollar.api.entity.User;

@Service
public class JwtTokenService {

	private final JwtEncoder jwtEncoder;
	private final String issuer;
	private final Duration accessTokenTtl;

	public JwtTokenService(
			JwtEncoder jwtEncoder,
			@Value("${smartcollar.security.jwt.issuer}") String issuer,
			Duration accessTokenTtl) {
		this.jwtEncoder = jwtEncoder;
		this.issuer = issuer;
		this.accessTokenTtl = accessTokenTtl;
	}

	public IssuedToken issueAccessToken(User user) {
		Instant issuedAt = Instant.now();
		Instant expiresAt = issuedAt.plus(accessTokenTtl);
		JwtClaimsSet claims = JwtClaimsSet.builder()
				.issuer(issuer)
				.subject(user.getId().toString())
				.issuedAt(issuedAt)
				.expiresAt(expiresAt)
				.build();
		JwsHeader header = JwsHeader.with(MacAlgorithm.HS256).type("JWT").build();
		String token = jwtEncoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue();
		return new IssuedToken(token, accessTokenTtl.toSeconds());
	}

	public record IssuedToken(String value, long expiresInSeconds) {
	}
}
