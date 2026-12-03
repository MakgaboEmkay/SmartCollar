package za.co.smartcollar.api.smartcare;

import java.net.URI;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import jakarta.validation.Valid;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.security.AuthenticatedUserIdService;
import za.co.smartcollar.api.smartcare.dto.AnimalHealthProfileRequest;
import za.co.smartcollar.api.smartcare.dto.AnimalHealthProfileResponse;
import za.co.smartcollar.api.smartcare.dto.HealthAlertLinkCreateRequest;
import za.co.smartcollar.api.smartcare.dto.HealthAlertLinkResponse;
import za.co.smartcollar.api.smartcare.dto.HealthRecordCreateRequest;
import za.co.smartcollar.api.smartcare.dto.HealthRecordResponse;
import za.co.smartcollar.api.smartcare.dto.HealthReminderCreateRequest;
import za.co.smartcollar.api.smartcare.dto.HealthReminderResponse;
import za.co.smartcollar.api.smartcare.dto.HealthReminderUpdateRequest;
import za.co.smartcollar.api.smartcare.dto.HealthTreatmentRevisionResponse;
import za.co.smartcollar.api.smartcare.dto.TreatmentRequest;
import za.co.smartcollar.api.smartcare.dto.TreatmentResponse;
import za.co.smartcollar.api.smartcare.dto.VaccinationCreateRequest;
import za.co.smartcollar.api.smartcare.dto.VaccinationResponse;
import za.co.smartcollar.api.smartcare.dto.VeterinaryVisitCreateRequest;
import za.co.smartcollar.api.smartcare.dto.VeterinaryVisitResponse;

@RestController
@RequestMapping("/api/farms/{farmId}/animals/{animalId}/health")
public class SmartCareController {

	private final SmartCareService smartCareService;
	private final AuthenticatedUserIdService authenticatedUserIdService;

	public SmartCareController(
			SmartCareService smartCareService,
			AuthenticatedUserIdService authenticatedUserIdService) {
		this.smartCareService = smartCareService;
		this.authenticatedUserIdService = authenticatedUserIdService;
	}

	@GetMapping("/profile")
	public ResponseEntity<AnimalHealthProfileResponse> profile(
			@PathVariable Long farmId, @PathVariable Long animalId) {
		return noStore(smartCareService.getProfile(userId(), farmId, animalId));
	}

	@PutMapping("/profile")
	public ResponseEntity<AnimalHealthProfileResponse> updateProfile(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody AnimalHealthProfileRequest request) {
		return noStore(smartCareService.updateProfile(userId(), farmId, animalId, request));
	}

	@GetMapping("/records")
	public ResponseEntity<PageResponse<HealthRecordResponse>> records(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		return noStore(smartCareService.listHealthRecords(userId(), farmId, animalId, page, size));
	}

	@PostMapping("/records")
	public ResponseEntity<HealthRecordResponse> createRecord(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody HealthRecordCreateRequest request) {
		HealthRecordResponse response =
				smartCareService.createHealthRecord(userId(), farmId, animalId, request);
		return created(path(farmId, animalId, "/records/" + response.recordId()), response);
	}

	@GetMapping("/records/{recordId}")
	public ResponseEntity<HealthRecordResponse> record(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long recordId) {
		return noStore(smartCareService.getHealthRecord(userId(), farmId, animalId, recordId));
	}

	@GetMapping("/records/{recordId}/herd-guardian-links")
	public ResponseEntity<java.util.List<HealthAlertLinkResponse>> alertLinks(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long recordId) {
		return noStore(smartCareService.listAlertLinks(userId(), farmId, animalId, recordId));
	}

	@PostMapping("/records/{recordId}/herd-guardian-links")
	public ResponseEntity<HealthAlertLinkResponse> linkAlertOrDetection(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@PathVariable Long recordId,
			@Valid @RequestBody HealthAlertLinkCreateRequest request) {
		HealthAlertLinkResponse response = smartCareService.linkAlertOrDetection(
				userId(), farmId, animalId, recordId, request);
		return created(
				path(farmId, animalId, "/records/" + recordId + "/herd-guardian-links/" + response.linkId()),
				response);
	}

	@GetMapping("/vaccinations")
	public ResponseEntity<PageResponse<VaccinationResponse>> vaccinations(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		return noStore(smartCareService.listVaccinations(userId(), farmId, animalId, page, size));
	}

	@PostMapping("/vaccinations")
	public ResponseEntity<VaccinationResponse> createVaccination(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody VaccinationCreateRequest request) {
		VaccinationResponse response =
				smartCareService.createVaccination(userId(), farmId, animalId, request);
		return created(path(farmId, animalId, "/vaccinations/" + response.recordId()), response);
	}

	@GetMapping("/vaccinations/{recordId}")
	public ResponseEntity<VaccinationResponse> vaccination(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long recordId) {
		return noStore(smartCareService.getVaccination(userId(), farmId, animalId, recordId));
	}

	@GetMapping("/treatments")
	public ResponseEntity<PageResponse<TreatmentResponse>> treatments(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		return noStore(smartCareService.listTreatments(userId(), farmId, animalId, page, size));
	}

	@PostMapping("/treatments")
	public ResponseEntity<TreatmentResponse> createTreatment(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody TreatmentRequest request) {
		TreatmentResponse response =
				smartCareService.createTreatment(userId(), farmId, animalId, request);
		return created(path(farmId, animalId, "/treatments/" + response.recordId()), response);
	}

	@GetMapping("/treatments/{recordId}")
	public ResponseEntity<TreatmentResponse> treatment(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long recordId) {
		return noStore(smartCareService.getTreatment(userId(), farmId, animalId, recordId));
	}

	@PutMapping("/treatments/{recordId}")
	public ResponseEntity<TreatmentResponse> updateTreatment(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@PathVariable Long recordId,
			@Valid @RequestBody TreatmentRequest request) {
		return noStore(
				smartCareService.updateTreatment(userId(), farmId, animalId, recordId, request));
	}

	@GetMapping("/treatments/{recordId}/revisions")
	public ResponseEntity<PageResponse<HealthTreatmentRevisionResponse>> treatmentRevisions(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@PathVariable Long recordId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		return noStore(smartCareService.listTreatmentRevisions(
				userId(), farmId, animalId, recordId, page, size));
	}

	@GetMapping("/veterinary-visits")
	public ResponseEntity<PageResponse<VeterinaryVisitResponse>> veterinaryVisits(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		return noStore(smartCareService.listVeterinaryVisits(userId(), farmId, animalId, page, size));
	}

	@PostMapping("/veterinary-visits")
	public ResponseEntity<VeterinaryVisitResponse> createVeterinaryVisit(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody VeterinaryVisitCreateRequest request) {
		VeterinaryVisitResponse response =
				smartCareService.createVeterinaryVisit(userId(), farmId, animalId, request);
		return created(path(farmId, animalId, "/veterinary-visits/" + response.recordId()), response);
	}

	@GetMapping("/veterinary-visits/{recordId}")
	public ResponseEntity<VeterinaryVisitResponse> veterinaryVisit(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long recordId) {
		return noStore(smartCareService.getVeterinaryVisit(userId(), farmId, animalId, recordId));
	}

	@GetMapping("/reminders")
	public ResponseEntity<PageResponse<HealthReminderResponse>> reminders(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@RequestParam(required = false) HealthReminderType reminderType,
			@RequestParam(required = false) String status,
			@RequestParam(defaultValue = "0") int page,
			@RequestParam(defaultValue = "20") int size) {
		return noStore(smartCareService.listReminders(
				userId(), farmId, animalId, reminderType, status, page, size));
	}

	@PostMapping("/reminders")
	public ResponseEntity<HealthReminderResponse> createReminder(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@Valid @RequestBody HealthReminderCreateRequest request) {
		HealthReminderResponse response =
				smartCareService.createReminder(userId(), farmId, animalId, request);
		return created(path(farmId, animalId, "/reminders/" + response.reminderId()), response);
	}

	@GetMapping("/reminders/{reminderId}")
	public ResponseEntity<HealthReminderResponse> reminder(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long reminderId) {
		return noStore(smartCareService.getReminder(userId(), farmId, animalId, reminderId));
	}

	@PutMapping("/reminders/{reminderId}")
	public ResponseEntity<HealthReminderResponse> updateReminder(
			@PathVariable Long farmId,
			@PathVariable Long animalId,
			@PathVariable Long reminderId,
			@Valid @RequestBody HealthReminderUpdateRequest request) {
		return noStore(smartCareService.updateReminder(
				userId(), farmId, animalId, reminderId, request));
	}

	@PostMapping("/reminders/{reminderId}/complete")
	public ResponseEntity<HealthReminderResponse> completeReminder(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long reminderId) {
		return noStore(smartCareService.completeReminder(userId(), farmId, animalId, reminderId));
	}

	@PostMapping("/reminders/{reminderId}/cancel")
	public ResponseEntity<HealthReminderResponse> cancelReminder(
			@PathVariable Long farmId, @PathVariable Long animalId, @PathVariable Long reminderId) {
		return noStore(smartCareService.cancelReminder(userId(), farmId, animalId, reminderId));
	}

	private Long userId() {
		return authenticatedUserIdService.requireCurrentUserId();
	}

	private String path(Long farmId, Long animalId, String suffix) {
		return "/api/farms/" + farmId + "/animals/" + animalId + "/health" + suffix;
	}

	private <T> ResponseEntity<T> created(String location, T response) {
		return ResponseEntity.created(URI.create(location))
				.cacheControl(CacheControl.noStore())
				.body(response);
	}

	private <T> ResponseEntity<T> noStore(T response) {
		return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(response);
	}
}
