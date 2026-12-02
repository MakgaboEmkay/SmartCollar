package za.co.smartcollar.api.auth.otp;

import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.dao.DuplicateKeyException;

@Service
public class OtpRateLimiter {

	private final JdbcTemplate jdbcTemplate;
	private final OtpCryptography cryptography;

	public OtpRateLimiter(JdbcTemplate jdbcTemplate, OtpCryptography cryptography) {
		this.jdbcTemplate = jdbcTemplate;
		this.cryptography = cryptography;
	}

	@Transactional(propagation = Propagation.REQUIRES_NEW)
	public boolean allow(String scope, String subject, int limit, Duration window) {
		String key = cryptography.hashRateLimitKey(scope, subject);
		Instant now = Instant.now();
		Instant cutoff = now.minus(window);
		jdbcTemplate.update(
				"DELETE FROM auth_otp_rate_limits WHERE window_started_at <= ?",
				Timestamp.from(cutoff));
		try {
			jdbcTemplate.update(
					"INSERT INTO auth_otp_rate_limits (scope_hash, window_started_at, request_count) "
							+ "VALUES (?, ?, 1)",
					key,
					Timestamp.from(now));
			return true;
		} catch (DuplicateKeyException duplicateKeyException) {
			int reset = jdbcTemplate.update(
					"UPDATE auth_otp_rate_limits SET window_started_at = ?, request_count = 1 "
							+ "WHERE scope_hash = ? AND window_started_at <= ?",
					Timestamp.from(now),
					key,
					Timestamp.from(cutoff));
			if (reset == 1) {
				return true;
			}
			return jdbcTemplate.update(
					"UPDATE auth_otp_rate_limits SET request_count = request_count + 1 "
							+ "WHERE scope_hash = ? AND window_started_at > ? AND request_count < ?",
					key,
					Timestamp.from(cutoff),
					limit) == 1;
		}
	}
}
