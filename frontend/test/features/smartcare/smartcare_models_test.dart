import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/features/smartcare/data/smartcare_models.dart';

void main() {
  test('parses backend SmartCare profile, records and paginated responses', () {
    final profile = SmartCareHealthProfile.fromJson({
      'profileId': 4,
      'farmId': 7,
      'animalId': 72,
      'healthStatus': 'REQUIRES_REVIEW',
      'healthNotes': 'Review scheduled',
      'knownAllergies': null,
      'healthConsiderations': 'Keep under observation',
      'lastReviewedAt': '2026-03-01T10:00:00Z',
      'nextReviewAt': '2026-04-01T10:00:00Z',
      'updatedBy': 42,
      'createdAt': '2026-03-01T10:00:00Z',
      'updatedAt': '2026-03-01T10:00:00Z',
    });
    final recordJson = {
      'recordId': 11,
      'farmId': 7,
      'animalId': 72,
      'recordType': 'NOTE',
      'title': 'Daily observation',
      'summary': null,
      'occurredAt': '2026-03-01T10:30:00Z',
      'createdBy': 42,
      'createdAt': '2026-03-01T10:35:00Z',
    };
    final record = SmartCareHealthRecord.fromJson(recordJson);
    final page = SmartCarePage<SmartCareHealthRecord>.fromJson({
      'content': [recordJson],
      'page': 0,
      'size': 20,
      'totalElements': 1,
      'totalPages': 1,
      'first': true,
      'last': true,
    }, itemFromJson: SmartCareHealthRecord.fromJson);

    expect(profile.healthStatus, 'REQUIRES_REVIEW');
    expect(profile.knownAllergies, isNull);
    expect(profile.updatedBy, 42);
    expect(record.summary, isNull);
    expect(page.content.single.recordId, 11);
    expect(page.totalElements, 1);
  });

  test(
    'parses nullable fields and LocalDate values without timezone shifting',
    () {
      final vaccination = SmartCareVaccination.fromJson({
        'recordId': 19,
        'farmId': 7,
        'animalId': 72,
        'vaccinationName': 'Routine vaccination',
        'vaccinationType': null,
        'administeredOn': '2026-03-04',
        'nextDueOn': null,
        'administrationStatus': 'COMPLETED',
        'nextDueStatus': 'NOT_SCHEDULED',
        'productDetails': null,
        'administeredBy': null,
        'notes': null,
        'supportingReference': null,
      });
      final treatment = SmartCareTreatment.fromJson({
        'recordId': 20,
        'farmId': 7,
        'animalId': 72,
        'treatmentReason': 'Recorded concern',
        'treatmentDescription': 'User-entered treatment details',
        'medicationName': null,
        'dosage': null,
        'administrationRoute': null,
        'frequency': null,
        'startedOn': '2026-03-04',
        'endedOn': null,
        'outcome': null,
        'notes': null,
        'administeredBy': null,
        'updatedBy': 42,
        'updatedAt': null,
      });

      expect(vaccination.administeredOn.year, 2026);
      expect(vaccination.administeredOn.month, 3);
      expect(vaccination.administeredOn.day, 4);
      expect(vaccination.nextDueOn, isNull);
      expect(treatment.medicationName, isNull);
      expect(treatment.endedOn, isNull);
    },
  );

  test('parses reminder status, treatment revisions and evidence links', () {
    final reminder = SmartCareReminder.fromJson({
      'reminderId': 8,
      'farmId': 7,
      'animalId': 72,
      'relatedRecordId': 11,
      'reminderType': 'HEALTH_REVIEW',
      'title': 'Review recorded health notes',
      'details': null,
      'dueAt': '2026-03-10T09:00:00Z',
      'status': 'OVERDUE',
      'completedAt': null,
      'createdBy': 42,
      'updatedBy': 42,
      'createdAt': '2026-03-01T10:00:00Z',
      'updatedAt': '2026-03-01T10:00:00Z',
    });
    final revision = SmartCareTreatmentRevision.fromJson({
      'revisionId': 2,
      'treatmentRecordId': 20,
      'revisionNumber': 1,
      'previousValuesJson': '{"dosage":null}',
      'changedBy': 42,
      'changedAt': '2026-03-02T10:00:00Z',
    });
    final link = SmartCareHealthAlertLink.fromJson({
      'linkId': 9,
      'healthRecordId': 11,
      'farmId': 7,
      'animalId': 72,
      'alertId': null,
      'detectionId': 33,
      'linkedBy': 42,
      'linkedAt': '2026-03-03T10:00:00Z',
    });

    expect(reminder.status, 'OVERDUE');
    expect(reminder.relatedRecordId, 11);
    expect(revision.revisionNumber, 1);
    expect(link.alertId, isNull);
    expect(link.detectionId, 33);
  });

  test(
    'serializes date-only and UTC timestamp requests from backend contract',
    () {
      final vaccination = SmartCareVaccinationRequest(
        vaccinationName: 'Routine',
        administeredOn: DateTime(2026, 3, 4),
        nextDueOn: DateTime(2026, 9, 4),
      );
      final reminder = SmartCareReminderRequest(
        reminderType: 'HEALTH_REVIEW',
        title: 'Review',
        dueAt: DateTime.parse('2026-03-10T09:00:00+02:00'),
      );

      expect(vaccination.toJson()['administeredOn'], '2026-03-04');
      expect(vaccination.toJson()['nextDueOn'], '2026-09-04');
      expect(reminder.toJson()['dueAt'], '2026-03-10T07:00:00.000Z');
    },
  );
}
