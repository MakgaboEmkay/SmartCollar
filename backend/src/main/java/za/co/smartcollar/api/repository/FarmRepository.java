package za.co.smartcollar.api.repository;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import za.co.smartcollar.api.entity.Farm;

public interface FarmRepository extends JpaRepository<Farm, Long> {

	List<Farm> findDistinctByMembers_User_Id(Long userId);

	Page<Farm> findDistinctByMembers_User_Id(Long userId, Pageable pageable);

	@Lock(LockModeType.PESSIMISTIC_WRITE)
	@Query("select farm from Farm farm where farm.id = :farmId")
	Optional<Farm> findByIdForUpdate(@Param("farmId") Long farmId);
}
