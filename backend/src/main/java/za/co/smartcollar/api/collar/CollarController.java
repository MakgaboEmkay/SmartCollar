package za.co.smartcollar.api.collar;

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
import za.co.smartcollar.api.collar.dto.CollarCreateRequest;
import za.co.smartcollar.api.collar.dto.CollarResponse;
import za.co.smartcollar.api.collar.dto.CollarUpdateRequest;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.Collar;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.service.CollarService;

@RestController
@RequestMapping("/api/farms/{farmId}/collars")
public class CollarController {

	private final CollarService collarService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public CollarController(CollarService collarService, AuthenticatedUserIdService authenticatedUserIdService) {
		this.collarService = collarService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping
	public PageResponse<CollarResponse> findCollars(
			@PathVariable Long farmId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Page<Collar> collars = collarService.findCollars(userId, farmId, Pagination.byId(page, size));
		return PageResponse.from(collars, collar -> CollarResponse.from(farmId, collar));
	}

	@PostMapping
	public ResponseEntity<CollarResponse> createCollar(
			@PathVariable Long farmId,
			@Valid @RequestBody CollarCreateRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Collar collar = collarService.createCollar(
				userId,
				farmId,
				request.animalId(),
				request.collarType(),
				request.deviceIdentifier(),
				request.name());
		return ResponseEntity.created(URI.create(
				"/api/farms/" + farmId + "/collars/" + collar.getId()))
				.body(CollarResponse.from(farmId, collar));
	}

	@GetMapping("/{collarId}")
	public CollarResponse getCollar(@PathVariable Long farmId, @PathVariable Long collarId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		return CollarResponse.from(farmId, collarService.getCollar(userId, farmId, collarId));
	}

	@PutMapping("/{collarId}")
	public CollarResponse updateCollar(
			@PathVariable Long farmId,
			@PathVariable Long collarId,
			@Valid @RequestBody CollarUpdateRequest request) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		Collar collar = collarService.updateCollar(
				userId,
				farmId,
				collarId,
				request.animalId(),
				request.collarType(),
				request.deviceIdentifier(),
				request.name(),
				request.active());
		return CollarResponse.from(farmId, collar);
	}

	@DeleteMapping("/{collarId}")
	public ResponseEntity<Void> deleteCollar(@PathVariable Long farmId, @PathVariable Long collarId) {
		Long userId = authenticatedUserIdService.requireCurrentUserId();
		collarService.deleteCollar(userId, farmId, collarId);
		return ResponseEntity.noContent().build();
	}
}
