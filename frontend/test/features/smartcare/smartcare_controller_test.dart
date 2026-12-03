import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_api_client.dart';
import 'package:smartcollar_frontend/features/herd_guardian/data/herd_guardian_api_client.dart';
import 'package:smartcollar_frontend/features/monitoring/data/monitoring_api_client.dart';
import 'package:smartcollar_frontend/features/smartcare/application/smartcare_controller.dart';
import 'package:smartcollar_frontend/features/smartcare/data/smartcare_api_client.dart';

void main() {
  test(
    'loads farm-authorized records and derives dashboard counts from them',
    () async {
      final harness = _Harness();
      addTearDown(harness.close);

      await harness.controller.load();

      expect(harness.controller.selectedFarm?.name, 'North Farm');
      expect(harness.controller.animals.single.animal.name, 'Fern');
      expect(harness.controller.animalsWithProfiles, 1);
      expect(harness.controller.upcomingVaccinations, 1);
      expect(harness.controller.overdueVaccinations, 1);
      expect(harness.controller.activeTreatments, 1);
      expect(harness.controller.upcomingVeterinaryAppointments, 1);
      expect(harness.controller.upcomingReminders, 1);
      expect(harness.controller.overdueReminders, 1);
      expect(harness.controller.canWrite, isTrue);
      expect(harness.memberRequests, ['/api/farms/7/members/42']);
    },
  );

  test(
    'retains backend errors rather than showing empty successful totals',
    () async {
      final harness = _Harness(failVaccinations: true);
      addTearDown(harness.close);

      await harness.controller.load();

      expect(
        harness.controller.failureMessage,
        contains('temporarily unavailable'),
      );
      expect(harness.controller.animals, isEmpty);
      expect(harness.controller.isLoading, isFalse);
    },
  );

  test('uses farm role to expose read-only viewer permissions', () async {
    final harness = _Harness(role: 'VIEWER');
    addTearDown(harness.close);

    await harness.controller.load();

    expect(harness.controller.currentMember?.role, 'VIEWER');
    expect(harness.controller.canWrite, isFalse);
    expect(harness.controller.animalsWithProfiles, 1);
  });
}

class _Harness {
  _Harness({String role = 'STAFF', bool failVaccinations = false})
    : farmClient = FarmApiClient(
        accessTokenProvider: () => 'token',
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          if (request.url.path == '/api/farms') {
            return http.Response(jsonEncode(_page([_farmJson()])), 200);
          }
          if (request.url.path == '/api/farms/7/members/42') {
            _memberRequests.add(request.url.path);
            return http.Response(jsonEncode(_memberJson(role)), 200);
          }
          return http.Response('', 404);
        }),
      ),
      monitoringClient = MonitoringApiClient(
        accessTokenProvider: () => 'token',
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          expect(request.url.path, '/api/farms/7/animals');
          return http.Response(jsonEncode(_page([_animalJson()])), 200);
        }),
      ),
      smartCareClient = SmartCareApiClient(
        accessTokenProvider: () => 'token',
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          if (failVaccinations && request.url.path.endsWith('/vaccinations')) {
            return http.Response('{}', 503);
          }
          if (request.url.path.endsWith('/profile')) {
            return http.Response(jsonEncode(_profileJson()), 200);
          }
          if (request.url.path.endsWith('/records')) {
            return http.Response(jsonEncode(_page([_recordJson()])), 200);
          }
          if (request.url.path.endsWith('/vaccinations')) {
            return http.Response(
              jsonEncode(
                _page([
                  _vaccinationJson(
                    id: 21,
                    dueStatus: 'UPCOMING',
                    dueOn: '2026-04-04',
                  ),
                  _vaccinationJson(
                    id: 22,
                    dueStatus: 'OVERDUE',
                    dueOn: '2026-01-04',
                  ),
                ]),
              ),
              200,
            );
          }
          if (request.url.path.endsWith('/treatments')) {
            return http.Response(jsonEncode(_page([_treatmentJson()])), 200);
          }
          if (request.url.path.endsWith('/reminders')) {
            return http.Response(
              jsonEncode(
                _page([
                  _reminderJson(
                    id: 31,
                    type: 'VETERINARY_APPOINTMENT',
                    status: 'PENDING',
                  ),
                  _reminderJson(
                    id: 32,
                    type: 'HEALTH_REVIEW',
                    status: 'OVERDUE',
                  ),
                ]),
              ),
              200,
            );
          }
          if (request.url.path.endsWith('/veterinary-visits')) {
            return http.Response(jsonEncode(_page([])), 200);
          }
          return http.Response('{}', 404);
        }),
      ),
      herdGuardianClient = HerdGuardianApiClient(
        accessTokenProvider: () => 'token',
        baseUrl: 'http://api.test',
        client: MockClient((_) async => http.Response('{}', 200)),
      ) {
    _memberRequests.clear();
    controller = SmartCareDashboardController(
      farmApiClient: farmClient,
      monitoringApiClient: monitoringClient,
      smartCareApiClient: smartCareClient,
      herdGuardianApiClient: herdGuardianClient,
      currentUserId: () => 42,
    );
  }

  static final List<String> _memberRequests = [];
  List<String> get memberRequests => _memberRequests;
  final FarmApiClient farmClient;
  final MonitoringApiClient monitoringClient;
  final SmartCareApiClient smartCareClient;
  final HerdGuardianApiClient herdGuardianClient;
  late final SmartCareDashboardController controller;

  void close() {
    controller.dispose();
    farmClient.close();
    monitoringClient.close();
    smartCareClient.close();
    herdGuardianClient.close();
  }
}

Map<String, Object?> _page(List<Map<String, Object?>> content) => {
  'content': content,
  'page': 0,
  'size': 100,
  'totalElements': content.length,
  'totalPages': content.isEmpty ? 0 : 1,
  'first': true,
  'last': true,
};

Map<String, Object?> _farmJson() => {
  'id': 7,
  'name': 'North Farm',
  'description': null,
  'addressLine': null,
  'locality': null,
  'region': null,
  'country': null,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _memberJson(String role) => {
  'farmId': 7,
  'userId': 42,
  'fullName': 'Farmer',
  'role': role,
  'createdAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _animalJson() => {
  'id': 72,
  'farmId': 7,
  'name': 'Fern',
  'tagIdentifier': 'T-72',
  'species': 'Cattle',
  'breed': 'Nguni',
  'sex': 'FEMALE',
  'dateOfBirth': '2022-01-01',
  'notes': null,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _profileJson() => {
  'profileId': 4,
  'farmId': 7,
  'animalId': 72,
  'healthStatus': 'STABLE',
  'healthNotes': null,
  'knownAllergies': null,
  'healthConsiderations': null,
  'lastReviewedAt': null,
  'nextReviewAt': null,
  'updatedBy': 42,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _recordJson() => {
  'recordId': 11,
  'farmId': 7,
  'animalId': 72,
  'recordType': 'NOTE',
  'title': 'Daily observation',
  'summary': 'User-entered note',
  'occurredAt': '2026-03-01T10:00:00Z',
  'createdBy': 42,
  'createdAt': '2026-03-01T10:00:00Z',
};

Map<String, Object?> _vaccinationJson({
  required int id,
  required String dueStatus,
  required String dueOn,
}) => {
  'recordId': id,
  'farmId': 7,
  'animalId': 72,
  'vaccinationName': 'Routine vaccination',
  'vaccinationType': null,
  'administeredOn': '2026-02-01',
  'nextDueOn': dueOn,
  'administrationStatus': 'COMPLETED',
  'nextDueStatus': dueStatus,
  'productDetails': null,
  'administeredBy': 'Staff member',
  'notes': null,
  'supportingReference': null,
};

Map<String, Object?> _treatmentJson() => {
  'recordId': 25,
  'farmId': 7,
  'animalId': 72,
  'treatmentReason': 'Recorded concern',
  'treatmentDescription': 'User-entered details',
  'medicationName': null,
  'dosage': null,
  'administrationRoute': null,
  'frequency': null,
  'startedOn': '2026-01-01',
  'endedOn': null,
  'outcome': null,
  'notes': null,
  'administeredBy': null,
  'updatedBy': 42,
  'updatedAt': null,
};

Map<String, Object?> _reminderJson({
  required int id,
  required String type,
  required String status,
}) => {
  'reminderId': id,
  'farmId': 7,
  'animalId': 72,
  'relatedRecordId': null,
  'reminderType': type,
  'title': 'Reminder',
  'details': null,
  'dueAt': '2026-04-01T10:00:00Z',
  'status': status,
  'completedAt': null,
  'createdBy': 42,
  'updatedBy': 42,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};
