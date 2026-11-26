package za.co.smartcollar.api.farm;

import java.net.URI;
import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.FarmMember;
import za.co.smartcollar.api.farm.dto.FarmMemberCreateRequest;
import za.co.smartcollar.api.farm.dto.FarmMemberResponse;
import za.co.smartcollar.api.farm.dto.FarmMemberRoleRequest;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.service.FarmMemberService;

@RestController
@RequestMapping("/api/farms/{farmId}/members")
public class FarmMemberController {

	private final FarmMemberService farmMemberService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public FarmMemberController(
			FarmMemberService farmMemberService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.farmMemberService = farmMemberService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public PageResponse<FarmMemberResponse> findMembers(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Page<FarmMember> members = farmMemberService.findMembers(
				userId, farmId, Pagination.byMemberId(page, size));
		return PageResponse.from(members, FarmMemberResponse::from);
	}

	@GetMapping("/{memberUserId}")
	public FarmMemberResponse getMember(
			@PathVariable Long farmId,
			@PathVariable Long memberUserId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return FarmMemberResponse.from(farmMemberService.getMember(userId, farmId, memberUserId));
	}

	@PostMapping
	public ResponseEntity<FarmMemberResponse> addMember(
			@PathVariable Long farmId,
			@Valid @RequestBody FarmMemberCreateRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		FarmMember member = farmMemberService.addMember(userId, farmId, request.userId(), request.role());
		return ResponseEntity.created(URI.create(
				"/api/farms/" + farmId + "/members/" + member.getId().getUserId()))
				.body(FarmMemberResponse.from(member));
	}

	@PutMapping("/{memberUserId}")
	public FarmMemberResponse updateMemberRole(
			@PathVariable Long farmId,
			@PathVariable Long memberUserId,
			@Valid @RequestBody FarmMemberRoleRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return FarmMemberResponse.from(
				farmMemberService.updateMemberRole(userId, farmId, memberUserId, request.role()));
	}

	@DeleteMapping("/{memberUserId}")
	public ResponseEntity<Void> removeMember(
			@PathVariable Long farmId,
			@PathVariable Long memberUserId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		farmMemberService.removeMember(userId, farmId, memberUserId);
		return ResponseEntity.noContent().build();
	}
}
