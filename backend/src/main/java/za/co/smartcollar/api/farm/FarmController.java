package za.co.smartcollar.api.farm;

import java.net.URI;
import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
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
import za.co.smartcollar.api.entity.Farm;
import za.co.smartcollar.api.farm.dto.FarmRequest;
import za.co.smartcollar.api.farm.dto.FarmResponse;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.service.FarmService;

@RestController
@RequestMapping("/api/farms")
public class FarmController {

	private final FarmService farmService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public FarmController(FarmService farmService, AuthenticatedUserIdService authenticatedUserIdService) {
		this.farmService = farmService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public PageResponse<FarmResponse> findFarms(
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Page<Farm> farms = farmService.findFarmsForUser(userId, Pagination.byId(page, size));
		return PageResponse.from(farms, FarmResponse::from);
	}

	@PostMapping
	public ResponseEntity<FarmResponse> createFarm(@Valid @RequestBody FarmRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Farm farm = farmService.createFarm(
				userId,
				request.name(),
				request.description(),
				request.addressLine(),
				request.locality(),
				request.region(),
				request.country());
		return ResponseEntity.created(URI.create("/api/farms/" + farm.getId()))
				.body(FarmResponse.from(farm));
	}

	@GetMapping("/{farmId}")
	public FarmResponse getFarm(@PathVariable Long farmId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return FarmResponse.from(farmService.getFarm(userId, farmId));
	}

	@PutMapping("/{farmId}")
	public FarmResponse updateFarm(
			@PathVariable Long farmId,
			@Valid @RequestBody FarmRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Farm farm = farmService.updateFarm(
				userId,
				farmId,
				request.name(),
				request.description(),
				request.addressLine(),
				request.locality(),
				request.region(),
				request.country());
		return FarmResponse.from(farm);
	}
}
