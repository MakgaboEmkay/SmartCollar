class SmartCarePage<T> {
  const SmartCarePage({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
  });

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;

  factory SmartCarePage.fromJson(
    Map<String, dynamic> json, {
    required T Function(Map<String, dynamic>) itemFromJson,
  }) {
    final content = json['content'];
    final first = json['first'];
    final last = json['last'];
    if (content is! List ||
        first is! bool ||
        last is! bool ||
        _requiredInt(json, 'page') < 0 ||
        _requiredInt(json, 'size') < 1 ||
        _requiredInt(json, 'totalElements') < 0 ||
        _requiredInt(json, 'totalPages') < 0) {
      throw const FormatException('Invalid paginated SmartCare response');
    }

    return SmartCarePage(
      content: content
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid SmartCare page item');
            }
            return itemFromJson(item);
          })
          .toList(growable: false),
      page: _requiredInt(json, 'page'),
      size: _requiredInt(json, 'size'),
      totalElements: _requiredInt(json, 'totalElements'),
      totalPages: _requiredInt(json, 'totalPages'),
      first: first,
      last: last,
    );
  }
}

class SmartCareHealthProfile {
  const SmartCareHealthProfile({
    required this.profileId,
    required this.farmId,
    required this.animalId,
    required this.healthStatus,
    required this.healthNotes,
    required this.knownAllergies,
    required this.healthConsiderations,
    required this.lastReviewedAt,
    required this.nextReviewAt,
    required this.updatedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final int profileId;
  final int farmId;
  final int animalId;
  final String healthStatus;
  final String? healthNotes;
  final String? knownAllergies;
  final String? healthConsiderations;
  final DateTime? lastReviewedAt;
  final DateTime? nextReviewAt;
  final int updatedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory SmartCareHealthProfile.fromJson(Map<String, dynamic> json) =>
      SmartCareHealthProfile(
        profileId: _requiredInt(json, 'profileId'),
        farmId: _requiredInt(json, 'farmId'),
        animalId: _requiredInt(json, 'animalId'),
        healthStatus: _requiredString(json, 'healthStatus'),
        healthNotes: _optionalString(json, 'healthNotes'),
        knownAllergies: _optionalString(json, 'knownAllergies'),
        healthConsiderations: _optionalString(json, 'healthConsiderations'),
        lastReviewedAt: _optionalDateTime(json, 'lastReviewedAt'),
        nextReviewAt: _optionalDateTime(json, 'nextReviewAt'),
        updatedBy: _requiredInt(json, 'updatedBy'),
        createdAt: _optionalDateTime(json, 'createdAt'),
        updatedAt: _optionalDateTime(json, 'updatedAt'),
      );
}

class SmartCareHealthProfileRequest {
  const SmartCareHealthProfileRequest({
    required this.healthStatus,
    this.healthNotes,
    this.knownAllergies,
    this.healthConsiderations,
    this.lastReviewedAt,
    this.nextReviewAt,
  });

  final String healthStatus;
  final String? healthNotes;
  final String? knownAllergies;
  final String? healthConsiderations;
  final DateTime? lastReviewedAt;
  final DateTime? nextReviewAt;

  Map<String, Object?> toJson() => {
    'healthStatus': healthStatus,
    'healthNotes': healthNotes,
    'knownAllergies': knownAllergies,
    'healthConsiderations': healthConsiderations,
    'lastReviewedAt': _dateTimeToJson(lastReviewedAt),
    'nextReviewAt': _dateTimeToJson(nextReviewAt),
  };
}

class SmartCareHealthRecord {
  const SmartCareHealthRecord({
    required this.recordId,
    required this.farmId,
    required this.animalId,
    required this.recordType,
    required this.title,
    required this.summary,
    required this.occurredAt,
    required this.createdBy,
    required this.createdAt,
  });

  final int recordId;
  final int farmId;
  final int animalId;
  final String recordType;
  final String title;
  final String? summary;
  final DateTime occurredAt;
  final int createdBy;
  final DateTime? createdAt;

  factory SmartCareHealthRecord.fromJson(Map<String, dynamic> json) =>
      SmartCareHealthRecord(
        recordId: _requiredInt(json, 'recordId'),
        farmId: _requiredInt(json, 'farmId'),
        animalId: _requiredInt(json, 'animalId'),
        recordType: _requiredString(json, 'recordType'),
        title: _requiredString(json, 'title'),
        summary: _optionalString(json, 'summary'),
        occurredAt: _requiredDateTime(json, 'occurredAt'),
        createdBy: _requiredInt(json, 'createdBy'),
        createdAt: _optionalDateTime(json, 'createdAt'),
      );
}

class SmartCareHealthRecordRequest {
  const SmartCareHealthRecordRequest({
    required this.title,
    required this.occurredAt,
    this.summary,
  });

  final String title;
  final String? summary;
  final DateTime occurredAt;

  Map<String, Object?> toJson() => {
    'title': title,
    'summary': summary,
    'occurredAt': _dateTimeToJson(occurredAt),
  };
}

class SmartCareVaccination {
  const SmartCareVaccination({
    required this.recordId,
    required this.farmId,
    required this.animalId,
    required this.vaccinationName,
    required this.vaccinationType,
    required this.administeredOn,
    required this.nextDueOn,
    required this.administrationStatus,
    required this.nextDueStatus,
    required this.productDetails,
    required this.administeredBy,
    required this.notes,
    required this.supportingReference,
  });

  final int recordId;
  final int farmId;
  final int animalId;
  final String vaccinationName;
  final String? vaccinationType;
  final DateTime administeredOn;
  final DateTime? nextDueOn;
  final String administrationStatus;
  final String nextDueStatus;
  final String? productDetails;
  final String? administeredBy;
  final String? notes;
  final String? supportingReference;

  factory SmartCareVaccination.fromJson(Map<String, dynamic> json) =>
      SmartCareVaccination(
        recordId: _requiredInt(json, 'recordId'),
        farmId: _requiredInt(json, 'farmId'),
        animalId: _requiredInt(json, 'animalId'),
        vaccinationName: _requiredString(json, 'vaccinationName'),
        vaccinationType: _optionalString(json, 'vaccinationType'),
        administeredOn: _requiredDateOnly(json, 'administeredOn'),
        nextDueOn: _optionalDateOnly(json, 'nextDueOn'),
        administrationStatus: _requiredString(json, 'administrationStatus'),
        nextDueStatus: _requiredString(json, 'nextDueStatus'),
        productDetails: _optionalString(json, 'productDetails'),
        administeredBy: _optionalString(json, 'administeredBy'),
        notes: _optionalString(json, 'notes'),
        supportingReference: _optionalString(json, 'supportingReference'),
      );
}

class SmartCareVaccinationRequest {
  const SmartCareVaccinationRequest({
    required this.vaccinationName,
    required this.administeredOn,
    this.vaccinationType,
    this.nextDueOn,
    this.productDetails,
    this.administeredBy,
    this.notes,
    this.supportingReference,
  });

  final String vaccinationName;
  final String? vaccinationType;
  final DateTime administeredOn;
  final DateTime? nextDueOn;
  final String? productDetails;
  final String? administeredBy;
  final String? notes;
  final String? supportingReference;

  Map<String, Object?> toJson() => {
    'vaccinationName': vaccinationName,
    'vaccinationType': vaccinationType,
    'administeredOn': _dateOnlyToJson(administeredOn),
    'nextDueOn': _dateOnlyToJson(nextDueOn),
    'productDetails': productDetails,
    'administeredBy': administeredBy,
    'notes': notes,
    'supportingReference': supportingReference,
  };
}

class SmartCareTreatment {
  const SmartCareTreatment({
    required this.recordId,
    required this.farmId,
    required this.animalId,
    required this.treatmentReason,
    required this.treatmentDescription,
    required this.medicationName,
    required this.dosage,
    required this.administrationRoute,
    required this.frequency,
    required this.startedOn,
    required this.endedOn,
    required this.outcome,
    required this.notes,
    required this.administeredBy,
    required this.updatedBy,
    required this.updatedAt,
  });

  final int recordId;
  final int farmId;
  final int animalId;
  final String treatmentReason;
  final String treatmentDescription;
  final String? medicationName;
  final String? dosage;
  final String? administrationRoute;
  final String? frequency;
  final DateTime startedOn;
  final DateTime? endedOn;
  final String? outcome;
  final String? notes;
  final String? administeredBy;
  final int updatedBy;
  final DateTime? updatedAt;

  factory SmartCareTreatment.fromJson(Map<String, dynamic> json) =>
      SmartCareTreatment(
        recordId: _requiredInt(json, 'recordId'),
        farmId: _requiredInt(json, 'farmId'),
        animalId: _requiredInt(json, 'animalId'),
        treatmentReason: _requiredString(json, 'treatmentReason'),
        treatmentDescription: _requiredString(json, 'treatmentDescription'),
        medicationName: _optionalString(json, 'medicationName'),
        dosage: _optionalString(json, 'dosage'),
        administrationRoute: _optionalString(json, 'administrationRoute'),
        frequency: _optionalString(json, 'frequency'),
        startedOn: _requiredDateOnly(json, 'startedOn'),
        endedOn: _optionalDateOnly(json, 'endedOn'),
        outcome: _optionalString(json, 'outcome'),
        notes: _optionalString(json, 'notes'),
        administeredBy: _optionalString(json, 'administeredBy'),
        updatedBy: _requiredInt(json, 'updatedBy'),
        updatedAt: _optionalDateTime(json, 'updatedAt'),
      );
}

class SmartCareTreatmentRequest {
  const SmartCareTreatmentRequest({
    required this.treatmentReason,
    required this.treatmentDescription,
    required this.startedOn,
    this.medicationName,
    this.dosage,
    this.administrationRoute,
    this.frequency,
    this.endedOn,
    this.outcome,
    this.notes,
    this.administeredBy,
  });

  final String treatmentReason;
  final String treatmentDescription;
  final String? medicationName;
  final String? dosage;
  final String? administrationRoute;
  final String? frequency;
  final DateTime startedOn;
  final DateTime? endedOn;
  final String? outcome;
  final String? notes;
  final String? administeredBy;

  Map<String, Object?> toJson() => {
    'treatmentReason': treatmentReason,
    'treatmentDescription': treatmentDescription,
    'medicationName': medicationName,
    'dosage': dosage,
    'administrationRoute': administrationRoute,
    'frequency': frequency,
    'startedOn': _dateOnlyToJson(startedOn),
    'endedOn': _dateOnlyToJson(endedOn),
    'outcome': outcome,
    'notes': notes,
    'administeredBy': administeredBy,
  };
}

class SmartCareTreatmentRevision {
  const SmartCareTreatmentRevision({
    required this.revisionId,
    required this.treatmentRecordId,
    required this.revisionNumber,
    required this.previousValuesJson,
    required this.changedBy,
    required this.changedAt,
  });

  final int revisionId;
  final int treatmentRecordId;
  final int revisionNumber;
  final String previousValuesJson;
  final int changedBy;
  final DateTime? changedAt;

  factory SmartCareTreatmentRevision.fromJson(Map<String, dynamic> json) =>
      SmartCareTreatmentRevision(
        revisionId: _requiredInt(json, 'revisionId'),
        treatmentRecordId: _requiredInt(json, 'treatmentRecordId'),
        revisionNumber: _requiredInt(json, 'revisionNumber'),
        previousValuesJson: _requiredString(json, 'previousValuesJson'),
        changedBy: _requiredInt(json, 'changedBy'),
        changedAt: _optionalDateTime(json, 'changedAt'),
      );
}

class SmartCareVeterinaryVisit {
  const SmartCareVeterinaryVisit({
    required this.recordId,
    required this.farmId,
    required this.animalId,
    required this.veterinarianName,
    required this.practiceName,
    required this.visitReason,
    required this.clinicalNotes,
    required this.findings,
    required this.recommendations,
    required this.visitedOn,
    required this.followUpOn,
    required this.relatedRecordIds,
  });

  final int recordId;
  final int farmId;
  final int animalId;
  final String? veterinarianName;
  final String? practiceName;
  final String visitReason;
  final String? clinicalNotes;
  final String? findings;
  final String? recommendations;
  final DateTime visitedOn;
  final DateTime? followUpOn;
  final List<int> relatedRecordIds;

  factory SmartCareVeterinaryVisit.fromJson(Map<String, dynamic> json) {
    final rawRelatedIds = json['relatedRecordIds'];
    if (rawRelatedIds is! List) {
      throw const FormatException(
        'Invalid relatedRecordIds in veterinary visit',
      );
    }
    return SmartCareVeterinaryVisit(
      recordId: _requiredInt(json, 'recordId'),
      farmId: _requiredInt(json, 'farmId'),
      animalId: _requiredInt(json, 'animalId'),
      veterinarianName: _optionalString(json, 'veterinarianName'),
      practiceName: _optionalString(json, 'practiceName'),
      visitReason: _requiredString(json, 'visitReason'),
      clinicalNotes: _optionalString(json, 'clinicalNotes'),
      findings: _optionalString(json, 'findings'),
      recommendations: _optionalString(json, 'recommendations'),
      visitedOn: _requiredDateOnly(json, 'visitedOn'),
      followUpOn: _optionalDateOnly(json, 'followUpOn'),
      relatedRecordIds: rawRelatedIds
          .map((id) => _parseInt(id, 'relatedRecordIds'))
          .toList(growable: false),
    );
  }
}

class SmartCareVeterinaryVisitRequest {
  const SmartCareVeterinaryVisitRequest({
    required this.visitReason,
    required this.visitedOn,
    this.veterinarianName,
    this.practiceName,
    this.clinicalNotes,
    this.findings,
    this.recommendations,
    this.followUpOn,
    this.relatedRecordIds = const [],
  });

  final String? veterinarianName;
  final String? practiceName;
  final String visitReason;
  final String? clinicalNotes;
  final String? findings;
  final String? recommendations;
  final DateTime visitedOn;
  final DateTime? followUpOn;
  final List<int> relatedRecordIds;

  Map<String, Object?> toJson() => {
    'veterinarianName': veterinarianName,
    'practiceName': practiceName,
    'visitReason': visitReason,
    'clinicalNotes': clinicalNotes,
    'findings': findings,
    'recommendations': recommendations,
    'visitedOn': _dateOnlyToJson(visitedOn),
    'followUpOn': _dateOnlyToJson(followUpOn),
    'relatedRecordIds': relatedRecordIds,
  };
}

class SmartCareReminder {
  const SmartCareReminder({
    required this.reminderId,
    required this.farmId,
    required this.animalId,
    required this.relatedRecordId,
    required this.reminderType,
    required this.title,
    required this.details,
    required this.dueAt,
    required this.status,
    required this.completedAt,
    required this.createdBy,
    required this.updatedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final int reminderId;
  final int farmId;
  final int animalId;
  final int? relatedRecordId;
  final String reminderType;
  final String title;
  final String? details;
  final DateTime dueAt;
  final String status;
  final DateTime? completedAt;
  final int createdBy;
  final int updatedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory SmartCareReminder.fromJson(Map<String, dynamic> json) =>
      SmartCareReminder(
        reminderId: _requiredInt(json, 'reminderId'),
        farmId: _requiredInt(json, 'farmId'),
        animalId: _requiredInt(json, 'animalId'),
        relatedRecordId: _optionalInt(json, 'relatedRecordId'),
        reminderType: _requiredString(json, 'reminderType'),
        title: _requiredString(json, 'title'),
        details: _optionalString(json, 'details'),
        dueAt: _requiredDateTime(json, 'dueAt'),
        status: _requiredString(json, 'status'),
        completedAt: _optionalDateTime(json, 'completedAt'),
        createdBy: _requiredInt(json, 'createdBy'),
        updatedBy: _requiredInt(json, 'updatedBy'),
        createdAt: _optionalDateTime(json, 'createdAt'),
        updatedAt: _optionalDateTime(json, 'updatedAt'),
      );
}

class SmartCareReminderRequest {
  const SmartCareReminderRequest({
    required this.reminderType,
    required this.title,
    required this.dueAt,
    this.details,
    this.relatedRecordId,
  });

  final String reminderType;
  final String title;
  final String? details;
  final DateTime dueAt;
  final int? relatedRecordId;

  Map<String, Object?> toJson() => {
    'reminderType': reminderType,
    'title': title,
    'details': details,
    'dueAt': _dateTimeToJson(dueAt),
    'relatedRecordId': relatedRecordId,
  };
}

class SmartCareReminderUpdateRequest {
  const SmartCareReminderUpdateRequest({
    required this.reminderType,
    required this.title,
    required this.dueAt,
    this.details,
  });

  final String reminderType;
  final String title;
  final String? details;
  final DateTime dueAt;

  Map<String, Object?> toJson() => {
    'reminderType': reminderType,
    'title': title,
    'details': details,
    'dueAt': _dateTimeToJson(dueAt),
  };
}

class SmartCareHealthAlertLink {
  const SmartCareHealthAlertLink({
    required this.linkId,
    required this.healthRecordId,
    required this.farmId,
    required this.animalId,
    required this.alertId,
    required this.detectionId,
    required this.linkedBy,
    required this.linkedAt,
  });

  final int linkId;
  final int healthRecordId;
  final int farmId;
  final int animalId;
  final int? alertId;
  final int? detectionId;
  final int linkedBy;
  final DateTime? linkedAt;

  factory SmartCareHealthAlertLink.fromJson(Map<String, dynamic> json) =>
      SmartCareHealthAlertLink(
        linkId: _requiredInt(json, 'linkId'),
        healthRecordId: _requiredInt(json, 'healthRecordId'),
        farmId: _requiredInt(json, 'farmId'),
        animalId: _requiredInt(json, 'animalId'),
        alertId: _optionalInt(json, 'alertId'),
        detectionId: _optionalInt(json, 'detectionId'),
        linkedBy: _requiredInt(json, 'linkedBy'),
        linkedAt: _optionalDateTime(json, 'linkedAt'),
      );
}

class SmartCareHealthAlertLinkRequest {
  const SmartCareHealthAlertLinkRequest({this.alertId, this.detectionId});

  final int? alertId;
  final int? detectionId;

  Map<String, Object?> toJson() => {
    'alertId': alertId,
    'detectionId': detectionId,
  };
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return value.toInt();
}

int _parseInt(Object? value, String key) {
  if (value is! num || !value.isFinite || value % 1 != 0 || value < 1) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return value.toInt();
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  return _parseInt(value, key);
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value != null && value is! String) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return value as String?;
}

DateTime _requiredDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return parsed.toUtc();
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return parsed.toUtc();
}

DateTime _requiredDateOnly(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || !_dateOnlyPattern.hasMatch(value)) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return parsed;
}

DateTime? _optionalDateOnly(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String || !_dateOnlyPattern.hasMatch(value)) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Invalid $key in SmartCare response');
  }
  return parsed;
}

String? _dateTimeToJson(DateTime? value) => value?.toUtc().toIso8601String();

String? _dateOnlyToJson(DateTime? value) => value == null
    ? null
    : '${value.year.toString().padLeft(4, '0')}-'
          '${value.month.toString().padLeft(2, '0')}-'
          '${value.day.toString().padLeft(2, '0')}';

final RegExp _dateOnlyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
