package za.co.smartcollar.api.repository;

import java.util.Optional;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.DeviceCredential;

public interface DeviceCredentialRepository extends JpaRepository<DeviceCredential, String> {

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select credential from DeviceCredential credential where credential.credentialId = :credentialId")
	Optional<DeviceCredential> findByCredentialIdForUpdate(@Param("credentialId") String credentialId);
}
