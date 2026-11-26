package za.co.smartcollar.api.service;

import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.Optional;
import java.util.Set;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.entity.FarmMemberId;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.FarmMemberRepository;
import za.co.smartcollar.api.repository.FarmRepository;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.service.exception.FarmAccessDeniedException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@ExtendWith(MockitoExtension.class)
class FarmAuthorizationServiceTest {

	private static final Long USER_ID = 10L;
	private static final Long FARM_ID = 20L;

	@Mock
	private UserRepository userRepository;

	@Mock
	private FarmRepository farmRepository;

	@Mock
	private FarmMemberRepository farmMemberRepository;

	private FarmAuthorizationService authorizationService;
	private Farm farm;
	private User user;

	@BeforeEach
	void setUp() {
		authorizationService = new FarmAuthorizationService(userRepository, farmRepository, farmMemberRepository);
		farm = new Farm("Test farm");
		farm.setId(FARM_ID);
		user = new User("user@example.test", "hash", "Test User");
		user.setId(USER_ID);
		lenient().when(userRepository.findById(USER_ID)).thenReturn(Optional.of(user));
		lenient().when(farmRepository.findById(FARM_ID)).thenReturn(Optional.of(farm));
	}

	@Test
	void permitsOwnerForOwnerRestrictedOperation() {
		mockMembership("OWNER");

		assertSame(farm, authorizationService.requireRole(USER_ID, FARM_ID, Set.of(FarmRole.OWNER)));
	}

	@Test
	void permitsStaffMemberForWriteRole() {
		mockMembership("STAFF");

		assertSame(farm, authorizationService.requireRole(
				USER_ID, FARM_ID, Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF)));
	}

	@Test
	void deniesMemberWithoutRequestedRole() {
		mockMembership("VIEWER");

		assertThrows(FarmAccessDeniedException.class,
				() -> authorizationService.requireRole(USER_ID, FARM_ID, Set.of(FarmRole.OWNER)));
	}

	@Test
	void deniesMembershipWithUnknownStoredRole() {
		mockMembership("SUPERUSER");

		assertThrows(FarmAccessDeniedException.class,
				() -> authorizationService.requireRole(USER_ID, FARM_ID, Set.of(FarmRole.OWNER)));
	}

	@Test
	void deniesUserWithoutFarmMembership() {
		when(farmMemberRepository.findById(new FarmMemberId(FARM_ID, USER_ID))).thenReturn(Optional.empty());

		assertThrows(FarmAccessDeniedException.class,
				() -> authorizationService.requireAccess(USER_ID, FARM_ID));
	}

	@Test
	void rejectsMissingUserBeforeCheckingFarmMembership() {
		when(userRepository.findById(USER_ID)).thenReturn(Optional.empty());

		assertThrows(ResourceNotFoundException.class,
				() -> authorizationService.requireAccess(USER_ID, FARM_ID));
	}

	@Test
	void rejectsMissingFarmBeforeCheckingMembership() {
		when(farmRepository.findById(FARM_ID)).thenReturn(Optional.empty());

		assertThrows(ResourceNotFoundException.class,
				() -> authorizationService.requireAccess(USER_ID, FARM_ID));
		verify(farmMemberRepository, org.mockito.Mockito.never()).findById(
				new FarmMemberId(FARM_ID, USER_ID));
	}

	private void mockMembership(String role) {
		FarmMember membership = new FarmMember(farm, user, role);
		when(farmMemberRepository.findById(new FarmMemberId(FARM_ID, USER_ID)))
				.thenReturn(Optional.of(membership));
	}
}
