package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.OtpChallenge;
import za.co.smartcollar.api.entity.OtpPurpose;

public interface OtpChallengeRepository extends JpaRepository<OtpChallenge, String> {

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select challenge from OtpChallenge challenge where challenge.challengeId = :id")
	Optional<OtpChallenge> findByIdForUpdate(@Param("id") String challengeId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select challenge from OtpChallenge challenge where challenge.challengeId = :id "
			+ "and challenge.purpose = :purpose")
	Optional<OtpChallenge> findForUpdate(
			@Param("id") String challengeId,
			@Param("purpose") OtpPurpose purpose);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select challenge from OtpChallenge challenge where challenge.resetTokenHash = :hash "
			+ "and challenge.purpose = :purpose")
	Optional<OtpChallenge> findByResetTokenHashForUpdate(
			@Param("hash") byte[] resetTokenHash,
			@Param("purpose") OtpPurpose purpose);

	@Modifying
	@Query("delete from OtpChallenge challenge where challenge.user.id = :userId "
			+ "and (challenge.invalidatedAt is not null or challenge.expiresAt <= :now)")
	int deleteInactiveForUser(
			@Param("userId") Long userId,
			@Param("now") java.time.Instant now);

	@Modifying
	@Query("update OtpChallenge challenge set challenge.invalidatedAt = :now "
			+ ", challenge.resetTokenHash = null, challenge.resetTokenExpiresAt = null "
			+ "where challenge.user.id = :userId and challenge.purpose = :purpose "
			+ "and challenge.invalidatedAt is null")
	int invalidateOutstanding(
			@Param("userId") Long userId,
			@Param("purpose") OtpPurpose purpose,
			@Param("now") java.time.Instant now);
}
