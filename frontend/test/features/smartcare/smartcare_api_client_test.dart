import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/smartcare/data/smartcare_api_client.dart';
import 'package:smartcollar_frontend/features/smartcare/data/smartcare_models.dart';

void main() {
  test(
    'uses authenticated backend routes and serializes profile updates',
    () async {
      final methods = <String>[];
      final client = SmartCareApiClient(
        baseUrl: 'http://api.test/',
        accessTokenProvider: () => 'session-token',
        client: MockClient((request) async {
          methods.add(request.method);
          expect(request.headers['authorization'], 'Bearer session-token');
          expect(request.headers['accept'], contains('application/json'));
          expect(request.url.path, '/api/farms/7/animals/72/health/profile');

          if (request.method == 'GET') {
            return http.Response(jsonEncode(_profileJson()), 200);
          }
          expect(request.method, 'PUT');
          expect(jsonDecode(request.body), {
            'healthStatus': 'UNDER_CARE',
            'healthNotes': 'Review requested',
            'knownAllergies': null,
            'healthConsiderations': null,
            'lastReviewedAt': '2026-03-01T10:00:00.000Z',
            'nextReviewAt': '2026-04-01T10:00:00.000Z',
          });
          return http.Response(
            jsonEncode(_profileJson(healthStatus: 'UNDER_CARE')),
            200,
          );
        }),
      );

      final existing = await client.getProfile(farmId: 7, animalId: 72);
      final updated = await client.updateProfile(
        farmId: 7,
        animalId: 72,
        request: SmartCareHealthProfileRequest(
          healthStatus: 'UNDER_CARE',
          healthNotes: 'Review requested',
          lastReviewedAt: DateTime.utc(2026, 3, 1, 10),
          nextReviewAt: DateTime.utc(2026, 4, 1, 10),
        ),
      );

      expect(existing?.profileId, 4);
      expect(updated.healthStatus, 'UNDER_CARE');
      expect(methods, ['GET', 'PUT']);
    },
  );

  test(
    'treats a missing profile as absent and filters reminder history',
    () async {
      var requestCount = 0;
      final client = SmartCareApiClient(
        baseUrl: 'http://api.test',
        accessTokenProvider: () => 'session-token',
        client: MockClient((request) async {
          requestCount++;
          if (request.url.path.endsWith('/profile')) {
            return http.Response('', 404);
          }
          expect(request.method, 'GET');
          expect(request.url.path, '/api/farms/7/animals/72/health/reminders');
          expect(request.url.queryParameters, {
            'reminderType': 'VACCINATION',
            'status': 'OVERDUE',
            'page': '2',
            'size': '15',
          });
          return http.Response(
            jsonEncode({
              'content': [_reminderJson()],
              'page': 2,
              'size': 15,
              'totalElements': 1,
              'totalPages': 3,
              'first': false,
              'last': true,
            }),
            200,
          );
        }),
      );

      expect(await client.getProfile(farmId: 7, animalId: 72), isNull);
      final reminders = await client.listReminders(
        farmId: 7,
        animalId: 72,
        reminderType: 'VACCINATION',
        status: 'OVERDUE',
        page: 2,
        size: 15,
      );

      expect(requestCount, 2);
      expect(reminders.content.single.status, 'OVERDUE');
      expect(reminders.page, 2);
    },
  );

  test('lists array evidence links and posts a detection link', () async {
    final requests = <http.Request>[];
    final client = SmartCareApiClient(
      baseUrl: 'http://api.test',
      accessTokenProvider: () => 'session-token',
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          expect(
            request.url.path,
            '/api/farms/7/animals/72/health/records/11/herd-guardian-links',
          );
          return http.Response(jsonEncode([_linkJson()]), 200);
        }
        expect(request.method, 'POST');
        expect(
          request.url.path,
          '/api/farms/7/animals/72/health/records/11/herd-guardian-links',
        );
        expect(jsonDecode(request.body), {'alertId': null, 'detectionId': 33});
        return http.Response(jsonEncode(_linkJson()), 201);
      }),
    );

    final links = await client.listAlertLinks(
      farmId: 7,
      animalId: 72,
      recordId: 11,
    );
    final created = await client.createAlertLink(
      farmId: 7,
      animalId: 72,
      recordId: 11,
      request: const SmartCareHealthAlertLinkRequest(detectionId: 33),
    );

    expect(links.single.detectionId, 33);
    expect(created.linkId, 9);
    expect(requests.map((request) => request.method), ['GET', 'POST']);
  });

  test('posts and completes reminders using lifecycle endpoints', () async {
    final methodsAndPaths = <String>[];
    final client = SmartCareApiClient(
      baseUrl: 'http://api.test',
      accessTokenProvider: () => 'session-token',
      client: MockClient((request) async {
        methodsAndPaths.add('${request.method} ${request.url.path}');
        if (request.method == 'POST' &&
            request.url.path.endsWith('/reminders')) {
          expect(jsonDecode(request.body), {
            'reminderType': 'HEALTH_REVIEW',
            'title': 'Review',
            'details': null,
            'dueAt': '2026-03-10T07:00:00.000Z',
            'relatedRecordId': 11,
          });
          return http.Response(jsonEncode(_reminderJson()), 201);
        }
        expect(
          request.url.path,
          '/api/farms/7/animals/72/health/reminders/8/complete',
        );
        return http.Response(
          jsonEncode(_reminderJson(status: 'COMPLETED')),
          200,
        );
      }),
    );

    final created = await client.createReminder(
      farmId: 7,
      animalId: 72,
      request: SmartCareReminderRequest(
        reminderType: 'HEALTH_REVIEW',
        title: 'Review',
        dueAt: DateTime.parse('2026-03-10T09:00:00+02:00'),
        relatedRecordId: 11,
      ),
    );
    final completed = await client.completeReminder(
      farmId: 7,
      animalId: 72,
      reminderId: 8,
    );

    expect(created.reminderId, 8);
    expect(completed.status, 'COMPLETED');
    expect(methodsAndPaths, [
      'POST /api/farms/7/animals/72/health/reminders',
      'POST /api/farms/7/animals/72/health/reminders/8/complete',
    ]);
  });

  test('rejects invalid IDs and pagination before sending requests', () async {
    var requests = 0;
    final client = SmartCareApiClient(
      accessTokenProvider: () => 'session-token',
      client: MockClient((_) async {
        requests++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      client.listHealthRecords(farmId: 0, animalId: 72),
      throwsA(isA<SmartCareApiException>()),
    );
    await expectLater(
      client.listReminders(farmId: 7, animalId: 72, size: 101),
      throwsA(isA<SmartCareApiException>()),
    );
    expect(requests, 0);
  });
}

Map<String, Object?> _profileJson({String healthStatus = 'STABLE'}) => {
  'profileId': 4,
  'farmId': 7,
  'animalId': 72,
  'healthStatus': healthStatus,
  'healthNotes': null,
  'knownAllergies': null,
  'healthConsiderations': null,
  'lastReviewedAt': '2026-03-01T10:00:00Z',
  'nextReviewAt': '2026-04-01T10:00:00Z',
  'updatedBy': 42,
  'createdAt': '2026-03-01T10:00:00Z',
  'updatedAt': '2026-03-01T10:00:00Z',
};

Map<String, Object?> _reminderJson({String status = 'OVERDUE'}) => {
  'reminderId': 8,
  'farmId': 7,
  'animalId': 72,
  'relatedRecordId': 11,
  'reminderType': 'VACCINATION',
  'title': 'Review vaccination',
  'details': null,
  'dueAt': '2026-03-10T07:00:00Z',
  'status': status,
  'completedAt': status == 'COMPLETED' ? '2026-03-10T08:00:00Z' : null,
  'createdBy': 42,
  'updatedBy': 42,
  'createdAt': '2026-03-01T10:00:00Z',
  'updatedAt': '2026-03-01T10:00:00Z',
};

Map<String, Object?> _linkJson() => {
  'linkId': 9,
  'healthRecordId': 11,
  'farmId': 7,
  'animalId': 72,
  'alertId': null,
  'detectionId': 33,
  'linkedBy': 42,
  'linkedAt': '2026-03-03T10:00:00Z',
};
