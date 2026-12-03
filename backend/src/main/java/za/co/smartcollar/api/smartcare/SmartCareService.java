package za.co.smartcollar.api.smartcare;

import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.ObjectMapper;
import za.co.smartcollar.api.dto.PageResponse;
import za.co.smartcollar.api.dto.Pagination;
import za.co.smartcollar.api.entity.Animal;
import za.co.smartcollar.api.entity.AnimalHealthProfile;
import za.co.smartcollar.api.entity.HealthRecord;
import za.co.smartcollar.api.entity.HealthRecordAlertLink;
import za.co.smartcollar.api.entity.HealthReminder;
import za.co.smartcollar.api.entity.HealthTreatmentRevision;
import za.co.smartcollar.api.entity.TreatmentRecord;
import za.co.smartcollar.api.entity.VaccinationRecord;
import za.co.smartcollar.api.entity.VeterinaryVisit;
import za.co.smartcollar.api.entity.VeterinaryVisitRelatedRecord;
import za.co.smartcollar.api.repository.AnimalHealthProfileRepository;
import za.co.smartcollar.api.repository.AnimalRepository;
import za.co.smartcollar.api.repository.HealthRecordAlertLinkRepository;
import za.co.smartcollar.api.repository.HealthRecordRepository;
import za.co.smartcollar.api.repository.HealthReminderRepository;
import za.co.smartcollar.api.repository.HealthTreatmentRevisionRepository;
import za.co.smartcollar.api.repository.HerdGuardianAlertRepository;
import za.co.smartcollar.api.repository.HerdGuardianDetectionRepository;
import za.co.smartcollar.api.repository.TreatmentRecordRepository;
import za.co.smartcollar.api.repository.VaccinationRecordRepository;
import za.co.smartcollar.api.repository.VeterinaryVisitRelatedRecordRepository;
import za.co.smartcollar.api.repository.VeterinaryVisitRepository;
import za.co.smartcollar.api.service.FarmAuthorizationService;
import za.co.smartcollar.api.service.FarmRole;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;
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

@Service
public class SmartCareService {

	private static final Set<FarmRole> WRITERS = Set.of(FarmRole.OWNER, FarmRole.ADMIN, FarmRole.STAFF);

	private final FarmAuthorizationService authorizationService;
	private final AnimalRepository animalRepository;
	private final AnimalHealthProfileRepository profileRepository;
	private final HealthRecordRepository healthRecordRepository;
	private final VaccinationRecordRepository vaccinationRepository;
	private final TreatmentRecordRepository treatmentRepository;
	private final HealthTreatmentRevisionRepository treatmentRevisionRepository;
	private final VeterinaryVisitRepository veterinaryVisitRepository;
	private final VeterinaryVisitRelatedRecordRepository visitRelatedRecordRepository;
	private final HealthReminderRepository reminderRepository;
	private final HealthRecordAlertLinkRepository alertLinkRepository;
	private final HerdGuardianAlertRepository alertRepository;
	private final HerdGuardianDetectionRepository detectionRepository;
	private final EntityManager entityManager;
	private final ObjectMapper objectMapper;

	public SmartCareService(
			FarmAuthorizationService authorizationService,
			AnimalRepository animalRepository,
			AnimalHealthProfileRepository profileRepository,
			HealthRecordRepository healthRecordRepository,
			VaccinationRecordRepository vaccinationRepository,
			TreatmentRecordRepository treatmentRepository,
			HealthTreatmentRevisionRepository treatmentRevisionRepository,
			VeterinaryVisitRepository veterinaryVisitRepository,
			VeterinaryVisitRelatedRecordRepository visitRelatedRecordRepository,
			HealthReminderRepository reminderRepository,
			HealthRecordAlertLinkRepository alertLinkRepository,
			HerdGuardianAlertRepository alertRepository,
			HerdGuardianDetectionRepository detectionRepository,
			EntityManager entityManager,
			ObjectMapper objectMapper) {
		this.authorizationService = authorizationService;
		this.animalRepository = animalRepository;
		this.profileRepository = profileRepository;
		this.healthRecordRepository = healthRecordRepository;
		this.vaccinationRepository = vaccinationRepository;
		this.treatmentRepository = treatmentRepository;
		this.treatmentRevisionRepository = treatmentRevisionRepository;
		this.veterinaryVisitRepository = veterinaryVisitRepository;
		this.visitRelatedRecordRepository = visitRelatedRecordRepository;
		this.reminderRepository = reminderRepository;
		this.alertLinkRepository = alertLinkRepository;
		this.alertRepository = alertRepository;
		this.detectionRepository = detectionRepository;
		this.entityManager = entityManager;
		this.objectMapper = objectMapper;
	}

	@Transactional(readOnly = true)
	public AnimalHealthProfileResponse getProfile(Long userId, Long farmId, Long animalId) {
		requireReadAccess(userId, farmId, animalId);
		AnimalHealthProfile profile = profileRepository.findByFarmIdAndAnimalId(farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Health profile not found"));
		return AnimalHealthProfileResponse.from(profile);
	}

	@Transactional
	public AnimalHealthProfileResponse updateProfile(
			Long userId, Long farmId, Long animalId, AnimalHealthProfileRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		AnimalHealthProfile profile = profileRepository.findByFarmIdAndAnimalId(farmId, animalId)
				.orElseGet(() -> new AnimalHealthProfile(
						farmId,
						animalId,
						request.healthStatus().name(),
						request.healthNotes(),
						request.knownAllergies(),
						request.healthConsiderations(),
						request.lastReviewedAt(),
						request.nextReviewAt(),
						userId));
		if (profile.getProfileId() != null) {
			profile.update(
					request.healthStatus().name(),
					request.healthNotes(),
					request.knownAllergies(),
					request.healthConsiderations(),
					request.lastReviewedAt(),
					request.nextReviewAt(),
					userId);
		}
		profile = profileRepository.saveAndFlush(profile);
		entityManager.refresh(profile);
		return AnimalHealthProfileResponse.from(profile);
	}

	@Transactional(readOnly = true)
	public PageResponse<HealthRecordResponse> listHealthRecords(
			Long userId, Long farmId, Long animalId, int page, int size) {
		requireReadAccess(userId, farmId, animalId);
		Page<HealthRecord> records = healthRecordRepository
				.findAllByFarmIdAndAnimalIdOrderByOccurredAtDescRecordIdDesc(
						farmId, animalId, Pagination.byMemberId(page, size));
		return PageResponse.from(records, HealthRecordResponse::from);
	}

	@Transactional(readOnly = true)
	public HealthRecordResponse getHealthRecord(Long userId, Long farmId, Long animalId, Long recordId) {
		requireReadAccess(userId, farmId, animalId);
		return HealthRecordResponse.from(requireHealthRecord(farmId, animalId, recordId));
	}

	@Transactional
	public HealthRecordResponse createHealthRecord(
			Long userId, Long farmId, Long animalId, HealthRecordCreateRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		HealthRecord record = healthRecordRepository.saveAndFlush(new HealthRecord(
				farmId,
				animalId,
				HealthRecordType.NOTE,
				request.title().trim(),
				normalize(request.summary()),
				request.occurredAt(),
				userId));
		entityManager.refresh(record);
		return HealthRecordResponse.from(record);
	}

	@Transactional(readOnly = true)
	public PageResponse<VaccinationResponse> listVaccinations(
			Long userId, Long farmId, Long animalId, int page, int size) {
		requireReadAccess(userId, farmId, animalId);
		Page<VaccinationRecord> records = vaccinationRepository
				.findAllByFarmIdAndAnimalIdOrderByAdministeredOnDescRecordIdDesc(
						farmId, animalId, Pagination.byMemberId(page, size));
		LocalDate today = LocalDate.now(ZoneOffset.UTC);
		return PageResponse.from(records, record -> VaccinationResponse.from(record, today));
	}

	@Transactional(readOnly = true)
	public VaccinationResponse getVaccination(
			Long userId, Long farmId, Long animalId, Long recordId) {
		requireReadAccess(userId, farmId, animalId);
		VaccinationRecord vaccination = vaccinationRepository
				.findByRecordIdAndFarmIdAndAnimalId(recordId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Vaccination record not found"));
		return VaccinationResponse.from(vaccination, LocalDate.now(ZoneOffset.UTC));
	}

	@Transactional
	public VaccinationResponse createVaccination(
			Long userId, Long farmId, Long animalId, VaccinationCreateRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		HealthRecord record = createParentRecord(
				farmId,
				animalId,
				HealthRecordType.VACCINATION,
				"Vaccination: " + request.vaccinationName().trim(),
				normalize(request.notes()),
				atStartOfDayUtc(request.administeredOn()),
				userId);
		VaccinationRecord vaccination = vaccinationRepository.saveAndFlush(new VaccinationRecord(
				record.getRecordId(),
				farmId,
				animalId,
				request.vaccinationName().trim(),
				normalize(request.vaccinationType()),
				request.administeredOn(),
				request.nextDueOn(),
				normalize(request.productDetails()),
				normalize(request.administeredBy()),
				normalize(request.notes()),
				normalize(request.supportingReference())));
		entityManager.refresh(vaccination);
		if (request.nextDueOn() != null) {
			createReminder(
					farmId,
					animalId,
					record.getRecordId(),
					HealthReminderType.VACCINATION,
					"Vaccination due: " + request.vaccinationName().trim(),
					"Due date recorded as " + request.nextDueOn(),
					atStartOfNextDayUtc(request.nextDueOn()),
					userId);
		}
		return VaccinationResponse.from(vaccination, LocalDate.now(ZoneOffset.UTC));
	}

	@Transactional(readOnly = true)
	public PageResponse<TreatmentResponse> listTreatments(
			Long userId, Long farmId, Long animalId, int page, int size) {
		requireReadAccess(userId, farmId, animalId);
		Page<TreatmentRecord> records = treatmentRepository
				.findAllByFarmIdAndAnimalIdOrderByStartedOnDescRecordIdDesc(
						farmId, animalId, Pagination.byMemberId(page, size));
		return PageResponse.from(records, TreatmentResponse::from);
	}

	@Transactional(readOnly = true)
	public TreatmentResponse getTreatment(Long userId, Long farmId, Long animalId, Long recordId) {
		requireReadAccess(userId, farmId, animalId);
		return TreatmentResponse.from(requireTreatment(farmId, animalId, recordId));
	}

	@Transactional
	public TreatmentResponse createTreatment(
			Long userId, Long farmId, Long animalId, TreatmentRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		HealthRecord record = createParentRecord(
				farmId,
				animalId,
				HealthRecordType.TREATMENT,
				"Treatment record",
				request.treatmentDescription().trim(),
				atStartOfDayUtc(request.startedOn()),
				userId);
		TreatmentRecord treatment = treatmentRepository.saveAndFlush(new TreatmentRecord(
				record.getRecordId(),
				farmId,
				animalId,
				request.treatmentReason().trim(),
				request.treatmentDescription().trim(),
				normalize(request.medicationName()),
				normalize(request.dosage()),
				normalize(request.administrationRoute()),
				normalize(request.frequency()),
				request.startedOn(),
				request.endedOn(),
				normalize(request.outcome()),
				normalize(request.notes()),
				normalize(request.administeredBy()),
				userId));
		entityManager.refresh(treatment);
		return TreatmentResponse.from(treatment);
	}

	@Transactional
	public TreatmentResponse updateTreatment(
			Long userId,
			Long farmId,
			Long animalId,
			Long recordId,
			TreatmentRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		HealthRecord parent = requireHealthRecord(farmId, animalId, recordId);
		if (parent.getRecordType() != HealthRecordType.TREATMENT) {
			throw new ResourceNotFoundException("Treatment record not found");
		}
		TreatmentRecord treatment = treatmentRepository.findForUpdate(recordId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Treatment record not found"));
		int revisionNumber = Math.toIntExact(
				treatmentRevisionRepository.countByTreatmentRecordIdAndFarmIdAndAnimalId(
						recordId, farmId, animalId) + 1);
		treatmentRevisionRepository.saveAndFlush(new HealthTreatmentRevision(
				recordId,
				farmId,
				animalId,
				revisionNumber,
				snapshotTreatment(treatment),
				userId));
		treatment.update(
				request.treatmentReason().trim(),
				request.treatmentDescription().trim(),
				normalize(request.medicationName()),
				normalize(request.dosage()),
				normalize(request.administrationRoute()),
				normalize(request.frequency()),
				request.startedOn(),
				request.endedOn(),
				normalize(request.outcome()),
				normalize(request.notes()),
				normalize(request.administeredBy()),
				userId);
		treatmentRepository.saveAndFlush(treatment);
		entityManager.refresh(treatment);
		return TreatmentResponse.from(treatment);
	}

	@Transactional(readOnly = true)
	public PageResponse<HealthTreatmentRevisionResponse> listTreatmentRevisions(
			Long userId, Long farmId, Long animalId, Long recordId, int page, int size) {
		requireReadAccess(userId, farmId, animalId);
		HealthRecord parent = requireHealthRecord(farmId, animalId, recordId);
		if (parent.getRecordType() != HealthRecordType.TREATMENT) {
			throw new ResourceNotFoundException("Treatment record not found");
		}
		Pageable pageable = Pagination.byMemberId(page, size);
		Page<HealthTreatmentRevision> revisions = treatmentRevisionRepository
				.findAllByTreatmentRecordIdAndFarmIdAndAnimalIdOrderByRevisionNumberDesc(
						recordId, farmId, animalId, pageable);
		return PageResponse.from(revisions, HealthTreatmentRevisionResponse::from);
	}

	@Transactional(readOnly = true)
	public PageResponse<VeterinaryVisitResponse> listVeterinaryVisits(
			Long userId, Long farmId, Long animalId, int page, int size) {
		requireReadAccess(userId, farmId, animalId);
		Page<VeterinaryVisit> visits = veterinaryVisitRepository
				.findAllByFarmIdAndAnimalIdOrderByVisitedOnDescRecordIdDesc(
						farmId, animalId, Pagination.byMemberId(page, size));
		List<Long> visitIds = visits.getContent().stream().map(VeterinaryVisit::getRecordId).toList();
		Map<Long, List<Long>> relatedByVisit = visitIds.isEmpty()
				? Map.of()
				: visitRelatedRecordRepository
						.findAllByVisitRecordIdInAndFarmIdAndAnimalIdOrderByVisitRecordIdAscRelatedRecordIdAsc(
								visitIds, farmId, animalId)
						.stream()
						.collect(Collectors.groupingBy(
								VeterinaryVisitRelatedRecord::getVisitRecordId,
								LinkedHashMap::new,
								Collectors.mapping(VeterinaryVisitRelatedRecord::getRelatedRecordId,
										Collectors.toList())));
		return PageResponse.from(visits, visit -> VeterinaryVisitResponse.from(
				visit, relatedByVisit.getOrDefault(visit.getRecordId(), List.of())));
	}

	@Transactional(readOnly = true)
	public VeterinaryVisitResponse getVeterinaryVisit(
			Long userId, Long farmId, Long animalId, Long recordId) {
		requireReadAccess(userId, farmId, animalId);
		VeterinaryVisit visit = veterinaryVisitRepository
				.findByRecordIdAndFarmIdAndAnimalId(recordId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Veterinary visit not found"));
		List<Long> relatedIds = visitRelatedRecordRepository
				.findAllByVisitRecordIdInAndFarmIdAndAnimalIdOrderByVisitRecordIdAscRelatedRecordIdAsc(
						List.of(recordId), farmId, animalId)
				.stream()
				.map(VeterinaryVisitRelatedRecord::getRelatedRecordId)
				.toList();
		return VeterinaryVisitResponse.from(visit, relatedIds);
	}

	@Transactional
	public VeterinaryVisitResponse createVeterinaryVisit(
			Long userId, Long farmId, Long animalId, VeterinaryVisitCreateRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		List<Long> relatedIds = request.relatedRecordIds() == null
				? List.of()
				: request.relatedRecordIds();
		if (relatedIds.stream().distinct().count() != relatedIds.size()) {
			throw new IllegalArgumentException("Related health record IDs must be unique");
		}
		List<HealthRecord> relatedRecords = relatedIds.isEmpty()
				? List.of()
				: healthRecordRepository.findAllByRecordIdInAndFarmIdAndAnimalId(
						relatedIds, farmId, animalId);
		if (relatedRecords.size() != relatedIds.size()
				|| relatedRecords.stream().anyMatch(record -> record.getRecordType() != HealthRecordType.TREATMENT
						&& record.getRecordType() != HealthRecordType.VACCINATION)) {
			throw new ResourceNotFoundException("Related treatment or vaccination not found for this animal");
		}
		HealthRecord parent = createParentRecord(
				farmId,
				animalId,
				HealthRecordType.VETERINARY_VISIT,
				"Veterinary visit",
				request.visitReason().trim(),
				atStartOfDayUtc(request.visitedOn()),
				userId);
		VeterinaryVisit visit = veterinaryVisitRepository.saveAndFlush(new VeterinaryVisit(
				parent.getRecordId(),
				farmId,
				animalId,
				normalize(request.veterinarianName()),
				normalize(request.practiceName()),
				request.visitReason().trim(),
				normalize(request.clinicalNotes()),
				normalize(request.findings()),
				normalize(request.recommendations()),
				request.visitedOn(),
				request.followUpOn()));
		if (!relatedIds.isEmpty()) {
			visitRelatedRecordRepository.saveAllAndFlush(relatedIds.stream()
					.map(relatedId -> new VeterinaryVisitRelatedRecord(
							parent.getRecordId(), relatedId, farmId, animalId, userId))
					.toList());
		}
		entityManager.refresh(visit);
		if (request.followUpOn() != null) {
			createReminder(
					farmId,
					animalId,
					parent.getRecordId(),
					HealthReminderType.TREATMENT_FOLLOW_UP,
					"Veterinary follow-up",
					"Follow-up date recorded as " + request.followUpOn(),
					atStartOfNextDayUtc(request.followUpOn()),
					userId);
		}
		return VeterinaryVisitResponse.from(visit, relatedIds);
	}

	@Transactional(readOnly = true)
	public PageResponse<HealthReminderResponse> listReminders(
			Long userId,
			Long farmId,
			Long animalId,
			HealthReminderType reminderType,
			String status,
			int page,
			int size) {
		requireReadAccess(userId, farmId, animalId);
		Pageable pageable = Pagination.byMemberId(page, size);
		Instant now = Instant.now();
		Page<HealthReminder> reminders;
		if ("OVERDUE".equals(status)) {
			reminders = reminderType == null
					? reminderRepository
							.findAllByFarmIdAndAnimalIdAndStatusAndDueAtBeforeOrderByDueAtAscReminderIdAsc(
									farmId, animalId, HealthReminderStatus.PENDING, now, pageable)
					: reminderRepository
							.findAllByFarmIdAndAnimalIdAndReminderTypeAndStatusAndDueAtBeforeOrderByDueAtAscReminderIdAsc(
									farmId, animalId, reminderType, HealthReminderStatus.PENDING, now, pageable);
		} else if ("PENDING".equals(status)) {
			reminders = reminderType == null
					? reminderRepository
							.findAllByFarmIdAndAnimalIdAndStatusAndDueAtGreaterThanEqualOrderByDueAtAscReminderIdAsc(
									farmId, animalId, HealthReminderStatus.PENDING, now, pageable)
					: reminderRepository
							.findAllByFarmIdAndAnimalIdAndReminderTypeAndStatusAndDueAtGreaterThanEqualOrderByDueAtAscReminderIdAsc(
									farmId, animalId, reminderType, HealthReminderStatus.PENDING, now, pageable);
		} else if (status != null) {
			HealthReminderStatus persistedStatus;
			try {
				persistedStatus = HealthReminderStatus.valueOf(status);
			} catch (IllegalArgumentException exception) {
				throw new IllegalArgumentException("Reminder status is not supported");
			}
			reminders = reminderType == null
					? reminderRepository.findAllByFarmIdAndAnimalIdAndStatusOrderByDueAtAscReminderIdAsc(
							farmId, animalId, persistedStatus, pageable)
					: reminderRepository
							.findAllByFarmIdAndAnimalIdAndReminderTypeAndStatusOrderByDueAtAscReminderIdAsc(
									farmId, animalId, reminderType, persistedStatus, pageable);
		} else {
			reminders = reminderType == null
					? reminderRepository.findAllByFarmIdAndAnimalIdOrderByDueAtAscReminderIdAsc(
							farmId, animalId, pageable)
					: reminderRepository.findAllByFarmIdAndAnimalIdAndReminderTypeOrderByDueAtAscReminderIdAsc(
							farmId, animalId, reminderType, pageable);
		}
		return PageResponse.from(reminders, reminder -> HealthReminderResponse.from(reminder, now));
	}

	@Transactional
	public HealthReminderResponse createReminder(
			Long userId, Long farmId, Long animalId, HealthReminderCreateRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		if (request.relatedRecordId() != null) {
			validateReminderRecord(
					farmId, animalId, request.relatedRecordId(), request.reminderType());
		}
		HealthReminder reminder = reminderRepository.saveAndFlush(new HealthReminder(
				farmId,
				animalId,
				request.relatedRecordId(),
				request.reminderType(),
				request.title().trim(),
				normalize(request.details()),
				request.dueAt(),
				userId));
		entityManager.refresh(reminder);
		return HealthReminderResponse.from(reminder, Instant.now());
	}

	@Transactional(readOnly = true)
	public HealthReminderResponse getReminder(
			Long userId, Long farmId, Long animalId, Long reminderId) {
		requireReadAccess(userId, farmId, animalId);
		HealthReminder reminder = reminderRepository.findByReminderIdAndFarmIdAndAnimalId(
						reminderId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Health reminder not found"));
		return HealthReminderResponse.from(reminder, Instant.now());
	}

	@Transactional
	public HealthReminderResponse updateReminder(
			Long userId,
			Long farmId,
			Long animalId,
			Long reminderId,
			HealthReminderUpdateRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		HealthReminder reminder = requireReminderForUpdate(farmId, animalId, reminderId);
		if (reminder.getStatus() != HealthReminderStatus.PENDING) {
			throw new ResourceConflictException("Only pending reminders can be changed");
		}
		if (reminder.getRelatedRecordId() != null) {
			validateReminderRecord(farmId, animalId, reminder.getRelatedRecordId(), request.reminderType());
		}
		reminder.update(
				request.reminderType(), request.title().trim(), normalize(request.details()), request.dueAt(), userId);
		reminderRepository.saveAndFlush(reminder);
		entityManager.refresh(reminder);
		return HealthReminderResponse.from(reminder, Instant.now());
	}

	@Transactional
	public HealthReminderResponse completeReminder(
			Long userId, Long farmId, Long animalId, Long reminderId) {
		requireWriteAccess(userId, farmId, animalId);
		HealthReminder reminder = requireReminderForUpdate(farmId, animalId, reminderId);
		if (reminder.getStatus() != HealthReminderStatus.PENDING) {
			throw new ResourceConflictException("Only pending reminders can be completed");
		}
		reminder.complete(Instant.now(), userId);
		reminderRepository.saveAndFlush(reminder);
		entityManager.refresh(reminder);
		return HealthReminderResponse.from(reminder, Instant.now());
	}

	@Transactional
	public HealthReminderResponse cancelReminder(
			Long userId, Long farmId, Long animalId, Long reminderId) {
		requireWriteAccess(userId, farmId, animalId);
		HealthReminder reminder = requireReminderForUpdate(farmId, animalId, reminderId);
		if (reminder.getStatus() != HealthReminderStatus.PENDING) {
			throw new ResourceConflictException("Only pending reminders can be cancelled");
		}
		reminder.cancel(userId);
		reminderRepository.saveAndFlush(reminder);
		entityManager.refresh(reminder);
		return HealthReminderResponse.from(reminder, Instant.now());
	}

	@Transactional(readOnly = true)
	public List<HealthAlertLinkResponse> listAlertLinks(
			Long userId, Long farmId, Long animalId, Long recordId) {
		requireReadAccess(userId, farmId, animalId);
		requireHealthRecord(farmId, animalId, recordId);
		return alertLinkRepository
				.findAllByHealthRecordIdAndFarmIdAndAnimalIdOrderByLinkedAtDescLinkIdDesc(
						recordId, farmId, animalId)
				.stream()
				.map(HealthAlertLinkResponse::from)
				.toList();
	}

	@Transactional
	public HealthAlertLinkResponse linkAlertOrDetection(
			Long userId,
			Long farmId,
			Long animalId,
			Long recordId,
			HealthAlertLinkCreateRequest request) {
		requireWriteAccess(userId, farmId, animalId);
		requireHealthRecord(farmId, animalId, recordId);
		Long alertId = request.alertId();
		Long detectionId = request.detectionId();
		if (alertId != null) {
			var alert = alertRepository.findByAlertIdAndFarmId(alertId, farmId)
					.orElseThrow(() -> new ResourceNotFoundException("Herd Guardian alert not found"));
			if (!alert.getAnimalId().equals(animalId)) {
				throw new ResourceNotFoundException("Herd Guardian alert not found for this animal");
			}
			if (detectionId != null && !Objects.equals(alert.getDetectionId(), detectionId)) {
				throw new IllegalArgumentException("The alert and detection do not refer to the same event");
			}
		}
		if (detectionId != null) {
			var detection = detectionRepository.findByDetectionIdAndFarmId(detectionId, farmId)
					.orElseThrow(() -> new ResourceNotFoundException("Herd Guardian detection not found"));
			if (!detection.getAnimalId().equals(animalId)) {
				throw new ResourceNotFoundException("Herd Guardian detection not found for this animal");
			}
		}
		HealthRecordAlertLink link = alertLinkRepository.saveAndFlush(new HealthRecordAlertLink(
				recordId, farmId, animalId, alertId, detectionId, userId));
		entityManager.refresh(link);
		return HealthAlertLinkResponse.from(link);
	}

	private HealthRecord createParentRecord(
			Long farmId,
			Long animalId,
			HealthRecordType type,
			String title,
			String summary,
			Instant occurredAt,
			Long userId) {
		HealthRecord record = healthRecordRepository.saveAndFlush(
				new HealthRecord(farmId, animalId, type, title, summary, occurredAt, userId));
		entityManager.refresh(record);
		return record;
	}

	private void createReminder(
			Long farmId,
			Long animalId,
			Long relatedRecordId,
			HealthReminderType type,
			String title,
			String details,
			Instant dueAt,
			Long userId) {
		HealthReminder reminder = reminderRepository.saveAndFlush(
				new HealthReminder(farmId, animalId, relatedRecordId, type, title, details, dueAt, userId));
		entityManager.refresh(reminder);
	}

	private void validateReminderRecord(
			Long farmId, Long animalId, Long recordId, HealthReminderType reminderType) {
		HealthRecord record = requireHealthRecord(farmId, animalId, recordId);
		boolean compatible = switch (reminderType) {
			case VACCINATION -> record.getRecordType() == HealthRecordType.VACCINATION;
			case MEDICATION, TREATMENT_FOLLOW_UP -> record.getRecordType() == HealthRecordType.TREATMENT
					|| record.getRecordType() == HealthRecordType.VETERINARY_VISIT;
			case VETERINARY_APPOINTMENT -> record.getRecordType() == HealthRecordType.VETERINARY_VISIT;
			case HEALTH_REVIEW -> true;
		};
		if (!compatible) {
			throw new IllegalArgumentException("Reminder type does not match the linked health record");
		}
	}

	private HealthRecord requireHealthRecord(Long farmId, Long animalId, Long recordId) {
		return healthRecordRepository.findByRecordIdAndFarmIdAndAnimalId(recordId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Health record not found for this animal"));
	}

	private TreatmentRecord requireTreatment(Long farmId, Long animalId, Long recordId) {
		HealthRecord parent = requireHealthRecord(farmId, animalId, recordId);
		if (parent.getRecordType() != HealthRecordType.TREATMENT) {
			throw new ResourceNotFoundException("Treatment record not found");
		}
		return treatmentRepository.findByRecordIdAndFarmIdAndAnimalId(recordId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Treatment record not found"));
	}

	private HealthReminder requireReminderForUpdate(Long farmId, Long animalId, Long reminderId) {
		return reminderRepository.findForUpdate(reminderId, farmId, animalId)
				.orElseThrow(() -> new ResourceNotFoundException("Health reminder not found"));
	}

	private void requireReadAccess(Long userId, Long farmId, Long animalId) {
		authorizationService.requireAccess(userId, farmId);
		requireAnimal(farmId, animalId);
	}

	private void requireWriteAccess(Long userId, Long farmId, Long animalId) {
		authorizationService.requireRole(userId, farmId, WRITERS);
		requireAnimal(farmId, animalId);
	}

	private Animal requireAnimal(Long farmId, Long animalId) {
		return animalRepository.findByIdAndFarm_Id(animalId, farmId)
				.orElseThrow(() -> new ResourceNotFoundException("Animal not found in this farm"));
	}

	private String snapshotTreatment(TreatmentRecord treatment) {
		try {
			return objectMapper.writeValueAsString(new TreatmentSnapshot(
					treatment.getTreatmentReason(),
					treatment.getTreatmentDescription(),
					treatment.getMedicationName(),
					treatment.getDosage(),
					treatment.getAdministrationRoute(),
					treatment.getFrequency(),
					treatment.getStartedOn(),
					treatment.getEndedOn(),
					treatment.getOutcome(),
					treatment.getNotes(),
					treatment.getAdministeredBy(),
					treatment.getUpdatedBy(),
					treatment.getUpdatedAt()));
		} catch (JacksonException exception) {
			throw new IllegalStateException("Treatment history could not be recorded", exception);
		}
	}

	private static Instant atStartOfDayUtc(LocalDate date) {
		return date.atStartOfDay().toInstant(ZoneOffset.UTC);
	}

	private static Instant atStartOfNextDayUtc(LocalDate date) {
		return date.plusDays(1).atStartOfDay().toInstant(ZoneOffset.UTC);
	}

	private static String normalize(String value) {
		if (value == null) {
			return null;
		}
		String normalized = value.trim();
		return normalized.isEmpty() ? null : normalized;
	}

	private record TreatmentSnapshot(
			String treatmentReason,
			String treatmentDescription,
			String medicationName,
			String dosage,
			String administrationRoute,
			String frequency,
			LocalDate startedOn,
			LocalDate endedOn,
			String outcome,
			String notes,
			String administeredBy,
			Long updatedBy,
			Instant updatedAt) {
	}
}
