package za.co.smartcollar.api.service;

import java.util.Arrays;
import java.util.List;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FarmRepository;
import za.co.smartcollar.api.service.exception.FarmAccessDeniedException;

@Service
public class FarmService {

	private static final Set<FarmRole> FARM_ADMINS = Set.of(FarmRole.OWNER, FarmRole.ADMIN);

	private final FarmAuthorizationService authorizationService;
	private final FarmRepository farmRepository;
	private final FarmMemberRepository farmMemberRepository;

	public FarmService(
			FarmAuthorizationService authorizationService,
			FarmRepository farmRepository,
			FarmMemberRepository farmMemberRepository) {
		this.authorizationService = authorizationService;
		this.farmRepository = farmRepository;
		this.farmMemberRepository = farmMemberRepository;
	}

	@Transactional
	public Farm createFarm(Long ownerUserId, String name) {
		return createFarm(ownerUserId, name, null, null, null, null, null);
	}

	@Transactional
	public Farm createFarm(
			Long ownerUserId,
			String name,
			String description,
			String addressLine,
			String locality,
			String region,
			String country) {
		validateFarmName(name);
		var owner = authorizationService.requireExistingUser(ownerUserId);
		Farm farm = new Farm(name);
		farm.setDescription(description);
		farm.setAddressLine(addressLine);
		farm.setLocality(locality);
		farm.setRegion(region);
		farm.setCountry(country);
		farm = farmRepository.saveAndFlush(farm);
		farmMemberRepository.save(new FarmMember(farm, owner, FarmRole.OWNER.name()));
		return farm;
	}

	@Transactional(readOnly = true)
	public List<Farm> findFarmsForUser(Long userId) {
		validateMembershipRoles(userId);
		return farmRepository.findDistinctByMembers_User_Id(userId);
	}

	@Transactional(readOnly = true)
	public Page<Farm> findFarmsForUser(Long userId, Pageable pageable) {
		validateMembershipRoles(userId);
		return farmRepository.findDistinctByMembers_User_Id(userId, pageable);
	}

	@Transactional(readOnly = true)
	public Farm getFarm(Long userId, Long farmId) {
		return authorizationService.requireAccess(userId, farmId);
	}

	@Transactional
	public Farm updateFarm(
			Long userId,
			Long farmId,
			String name,
			String description,
			String addressLine,
			String locality,
			String region,
			String country) {
		Farm farm = authorizationService.requireRole(userId, farmId, FARM_ADMINS);
		validateFarmName(name);
		farm.setName(name);
		farm.setDescription(description);
		farm.setAddressLine(addressLine);
		farm.setLocality(locality);
		farm.setRegion(region);
		farm.setCountry(country);
		return farmRepository.save(farm);
	}

	private void validateFarmName(String name) {
		if (!StringUtils.hasText(name)) {
			throw new IllegalArgumentException("Farm name must not be blank");
		}
	}

	private void validateMembershipRoles(Long userId) {
		authorizationService.requireExistingUser(userId);
		List<String> allowedRoles = Arrays.stream(FarmRole.values())
				.map(Enum::name)
				.toList();
		if (farmMemberRepository.existsByUser_IdAndRoleNotIn(userId, allowedRoles)) {
			throw new FarmAccessDeniedException("Farm membership has an unrecognized role");
		}
	}
}
