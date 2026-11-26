package za.co.smartcollar.api.service;

import java.util.List;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.FarmMemberId;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FarmRepository;
import za.co.smartcollar.api.service.exception.FarmAccessDeniedException;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class FarmMemberService {

	private static final Set<FarmRole> MANAGERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN);

	private final FarmAuthorizationService authorizationService;
	private final FarmMemberRepository farmMemberRepository;
	private final FarmRepository farmRepository;

	public FarmMemberService(
			FarmAuthorizationService authorizationService,
			FarmMemberRepository farmMemberRepository,
			FarmRepository farmRepository) {
		this.authorizationService = authorizationService;
		this.farmMemberRepository = farmMemberRepository;
		this.farmRepository = farmRepository;
	}

	@Transactional(readOnly = true)
	public List<FarmMember> findMembers(Long userId, Long farmId) {
		authorizationService.requireAccess(userId, farmId);
		return farmMemberRepository.findAllByFarm_Id(farmId);
	}

	@Transactional(readOnly = true)
	public Page<FarmMember> findMembers(Long userId, Long farmId, Pageable pageable) {
		authorizationService.requireAccess(userId, farmId);
		return farmMemberRepository.findAllByFarm_IdOrderByUser_IdAsc(farmId, pageable);
	}

	@Transactional(readOnly = true)
	public FarmMember getMember(Long userId, Long farmId, Long memberUserId) {
		authorizationService.requireAccess(userId, farmId);
		return farmMemberRepository.findById_FarmIdAndId_UserId(farmId, memberUserId)
				.orElseThrow(() -> new ResourceNotFoundException("Farm membership not found"));
	}

	@Transactional
	public FarmMember addMember(Long actorUserId, Long farmId, Long newUserId, String roleName) {
		FarmMember actorMembership = requireManagerMembership(actorUserId, farmId);
		FarmRole actorRole = requireManager(actorMembership);
		Farm farm = actorMembership.getFarm();
		User newUser = authorizationService.requireExistingUser(newUserId);
		FarmRole newRole = FarmRole.fromStoredValue(roleName)
				.orElseThrow(() -> new IllegalArgumentException("Role must be OWNER, ADMIN, STAFF, or VIEWER"));
		if (actorRole == FarmRole.ADMIN && newRole != FarmRole.STAFF && newRole != FarmRole.VIEWER) {
			throw new FarmAccessDeniedException("Admins may only add STAFF or VIEWER members");
		}
		if (farmMemberRepository.existsByFarm_IdAndUser_Id(farmId, newUserId)) {
			throw new ResourceConflictException("User is already a member of this farm");
		}
		return farmMemberRepository.save(new FarmMember(farm, newUser, newRole.name()));
	}

	@Transactional
	public FarmMember updateMemberRole(Long actorUserId, Long farmId, Long memberUserId, String roleName) {
		FarmMember actorMembership = requireManagerMembership(actorUserId, farmId);
		FarmRole actorRole = requireManager(actorMembership);
		FarmMember target = findMembership(farmId, memberUserId);
		FarmRole targetRole = FarmRole.fromStoredValue(target.getRole())
				.orElseThrow(() -> new FarmAccessDeniedException("Target membership has an unrecognized role"));
		FarmRole newRole = FarmRole.fromStoredValue(roleName)
				.orElseThrow(() -> new IllegalArgumentException("Role must be OWNER, ADMIN, STAFF, or VIEWER"));
		if (actorRole == FarmRole.ADMIN
				&& (targetRole == FarmRole.OWNER || targetRole == FarmRole.ADMIN
						|| newRole == FarmRole.OWNER || newRole == FarmRole.ADMIN)) {
			throw new FarmAccessDeniedException("Admins may only manage STAFF and VIEWER memberships");
		}
		if (targetRole == FarmRole.OWNER && newRole != FarmRole.OWNER) {
			requireAnotherOwner(farmId);
		}
		target.setRole(newRole.name());
		return farmMemberRepository.save(target);
	}

	@Transactional
	public void removeMember(Long actorUserId, Long farmId, Long memberUserId) {
		FarmMember actorMembership = requireManagerMembership(actorUserId, farmId);
		FarmRole actorRole = requireManager(actorMembership);
		FarmMember target = findMembership(farmId, memberUserId);
		FarmRole targetRole = FarmRole.fromStoredValue(target.getRole())
				.orElseThrow(() -> new FarmAccessDeniedException("Target membership has an unrecognized role"));
		if (actorRole == FarmRole.ADMIN && targetRole != FarmRole.STAFF && targetRole != FarmRole.VIEWER) {
			throw new FarmAccessDeniedException("Admins may only remove STAFF or VIEWER members");
		}
		if (targetRole == FarmRole.OWNER) {
			requireAnotherOwner(farmId);
		}
		farmMemberRepository.delete(target);
	}

	private FarmRole requireManager(FarmMember membership) {
		FarmRole role = FarmRole.fromStoredValue(membership.getRole())
				.orElseThrow(() -> new FarmAccessDeniedException("Farm membership has an unrecognized role"));
		if (!MANAGERS.contains(role)) {
			throw new FarmAccessDeniedException("Farm membership role does not allow member management");
		}
		return role;
	}

	private FarmMember requireManagerMembership(Long userId, Long farmId) {
		authorizationService.requireMembership(userId, farmId);
		farmRepository.findByIdForUpdate(farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Farm not found"));
		return authorizationService.requireMembership(userId, farmId);
	}

	private FarmMember findMembership(Long farmId, Long userId) {
		return farmMemberRepository.findById(new FarmMemberId(farmId, userId))
				.orElseThrow(() -> new ResourceNotFoundException("Farm membership not found"));
	}

	private void requireAnotherOwner(Long farmId) {
		if (farmMemberRepository.countByFarm_IdAndRole(farmId, FarmRole.OWNER.name()) <= 1) {
			throw new ResourceConflictException("A farm must retain at least one OWNER");
		}
	}
}
