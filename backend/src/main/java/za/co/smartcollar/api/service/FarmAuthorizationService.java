package za.co.smartcollar.api.service;

import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.FarmMemberId;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FarmRepository;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.service.exception.FarmAccessDeniedException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class FarmAuthorizationService {

	private static final String UNKNOWN_ROLE_MESSAGE = "Farm membership has an unrecognized role";

	private final UserRepository userRepository;
	private final FarmRepository farmRepository;
	private final FarmMemberRepository farmMemberRepository;

	public FarmAuthorizationService(
			UserRepository userRepository,
			FarmRepository farmRepository,
			FarmMemberRepository farmMemberRepository) {
		this.userRepository = userRepository;
		this.farmRepository = farmRepository;
		this.farmMemberRepository = farmMemberRepository;
	}

	@Transactional(readOnly = true)
	public User requireExistingUser(Long userId) {
		return userRepository.findById(userId)
				.orElseThrow(() -> new ResourceNotFoundException("User not found"));
	}

	@Transactional(readOnly = true)
	public Farm requireAccess(Long userId, Long farmId) {
		FarmMember membership = requireMembership(userId, farmId);
		FarmRole.fromStoredValue(membership.getRole())
				.orElseThrow(() -> new FarmAccessDeniedException(UNKNOWN_ROLE_MESSAGE));
		return membership.getFarm();
	}

	@Transactional(readOnly = true)
	public FarmMember requireMembership(Long userId, Long farmId) {
		requireExistingUser(userId);
		Farm farm = farmRepository.findById(farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Farm not found"));
		return farmMemberRepository.findById(new FarmMemberId(farm.getId(), userId))
				.orElseThrow(() -> new FarmAccessDeniedException("User is not a member of this farm"));
	}

	@Transactional(readOnly = true)
	public Farm requireRole(Long userId, Long farmId, Set<FarmRole> allowedRoles) {
		FarmMember membership = requireMembership(userId, farmId);
		if (allowedRoles == null || allowedRoles.isEmpty()) {
			throw new FarmAccessDeniedException("No farm roles are authorized for this operation");
		}
		FarmRole role = FarmRole.fromStoredValue(membership.getRole())
				.orElseThrow(() -> new FarmAccessDeniedException(UNKNOWN_ROLE_MESSAGE));
		if (!allowedRoles.contains(role)) {
			throw new FarmAccessDeniedException("Farm membership role does not allow this operation");
		}
		return membership.getFarm();
	}
}
