package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.FcmDeviceRegistration;

public interface FcmDeviceRegistrationRepository extends JpaRepository<FcmDeviceRegistration, Long> {

	Optional<FcmDeviceRegistration> findByUserIdAndInstallationId(Long userId, String installationId);

	Optional<FcmDeviceRegistration> findByRegistrationTargetHash(byte[] registrationTargetHash);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select device from FcmDeviceRegistration device
			where device.registrationTargetHash = :registrationTargetHash
			""")
	Optional<FcmDeviceRegistration> findByRegistrationTargetHashForUpdate(
			@Param("registrationTargetHash") byte[] registrationTargetHash);

	Optional<FcmDeviceRegistration> findByDeviceIdAndUserId(Long deviceId, Long userId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select device from FcmDeviceRegistration device
			where device.deviceId = :deviceId and device.userId = :userId
			""")
	Optional<FcmDeviceRegistration> findByDeviceIdAndUserIdForUpdate(
			@Param("deviceId") Long deviceId,
			@Param("userId") Long userId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("""
			select device from FcmDeviceRegistration device
			where device.userId = :userId and device.installationId = :installationId
			""")
	Optional<FcmDeviceRegistration> findByUserIdAndInstallationIdForUpdate(
			@Param("userId") Long userId,
			@Param("installationId") String installationId);

	List<FcmDeviceRegistration> findAllByUserIdAndActiveTrue(Long userId);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select device from FcmDeviceRegistration device where device.deviceId = :deviceId")
	Optional<FcmDeviceRegistration> findByIdForUpdate(@Param("deviceId") Long deviceId);
}
