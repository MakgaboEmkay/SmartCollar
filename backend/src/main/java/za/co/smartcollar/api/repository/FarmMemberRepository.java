package za.co.smartcollar.api.repository;

import java.util.List;
import java.util.Collection;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.FarmMemberId;

public interface FarmMemberRepository extends JpaRepository<FarmMember, FarmMemberId> {

	List<FarmMember> findAllByFarm_Id(Long farmId);

	@EntityGraph(attributePaths = "user")
	Page<FarmMember> findAllByFarm_IdOrderByUser_IdAsc(Long farmId, Pageable pageable);

	@EntityGraph(attributePaths = "user")
	java.util.Optional<FarmMember> findById_FarmIdAndId_UserId(Long farmId, Long userId);

	List<FarmMember> findAllByUser_Id(Long userId);

	boolean existsByFarm_IdAndUser_Id(Long farmId, Long userId);

	boolean existsByUser_IdAndRoleNotIn(Long userId, Collection<String> roles);

	long countByFarm_Id(Long farmId);

	long countByFarm_IdAndRole(Long farmId, String role);
}
