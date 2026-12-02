import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/herd_guardian/data/herd_guardian_api_client.dart';

void main() {
  test(
    'baseline and paginated reads use authenticated backend paths',
    () async {
      final seen = <http.Request>[];
      final client = _client((request) async {
        seen.add(request);
        if (request.url.path.endsWith('/baseline')) {
          return http.Response(jsonEncode(_baselineJson()), 200);
        }
        if (request.url.path.endsWith('/detections')) {
          expect(request.url.queryParameters, {
            'animalId': '72',
            'page': '1',
            'size': '20',
          });
          return http.Response(jsonEncode(_pageJson([_detectionJson()])), 200);
        }
        expect(request.url.queryParameters, {'page': '0', 'size': '20'});
        return http.Response(jsonEncode(_pageJson([_alertJson()])), 200);
      });

      final baseline = await client.getAnimalBaseline(farmId: 7, animalId: 72);
      final detections = await client.listDetections(
        farmId: 7,
        animalId: 72,
        page: 1,
      );
      final alerts = await client.listActiveAlerts(farmId: 7);

      expect(seen.map((request) => request.url.path), [
        '/api/farms/7/animals/72/herd-guardian/baseline',
        '/api/farms/7/herd-guardian/detections',
        '/api/farms/7/herd-guardian/alerts',
      ]);
      expect(
        seen.every(
          (request) =>
              request.headers['authorization'] == 'Bearer test-access-token',
        ),
        isTrue,
      );
      expect(baseline.metrics.single.sampleCount, 10);
      expect(detections.content.single.detectionId, 91);
      expect(alerts.content.single.alertId, 501);
    },
  );

  test('alert detail and evidence requests use their exact routes', () async {
    final client = _client((request) async {
      if (request.url.path.endsWith('/evidence')) {
        expect(request.url.queryParameters, {'page': '2', 'size': '20'});
        return http.Response(jsonEncode(_pageJson([_detectionJson()])), 200);
      }
      return http.Response(jsonEncode(_alertJson()), 200);
    });

    final alert = await client.getAlert(farmId: 7, alertId: 501);
    final evidence = await client.getAlertEvidence(
      farmId: 7,
      alertId: 501,
      page: 2,
    );

    expect(alert.supportingDetectionCount, 2);
    expect(evidence.content.single.eventUuid, 'event-44');
  });

  test(
    'ML assessment lookup uses the farm-scoped reading route and auth',
    () async {
      http.Request? seen;
      final client = _client((request) async {
        seen = request;
        return http.Response(jsonEncode(_mlAssessmentJson()), 200);
      });

      final assessment = await client.getMlAssessment(farmId: 7, readingId: 44);

      expect(seen!.url.path, '/api/farms/7/herd-guardian/ml-assessments/44');
      expect(seen!.headers['authorization'], 'Bearer test-access-token');
      expect(assessment.readingId, 44);
      expect(assessment.status, 'COMPLETED');
    },
  );

  test('ML assessment history sends filters and parses pagination', () async {
    http.Request? seen;
    final client = _client((request) async {
      seen = request;
      return http.Response(jsonEncode(_pageJson([_mlAssessmentJson()])), 200);
    });
    final from = DateTime.utc(2026, 12, 1, 10);
    final to = DateTime.utc(2026, 12, 2, 10);

    final history = await client.listMlAssessments(
      farmId: 7,
      animalId: 72,
      status: 'COMPLETED',
      from: from,
      to: to,
      page: 1,
      size: 5,
    );

    expect(seen!.url.path, '/api/farms/7/herd-guardian/ml-assessments');
    expect(seen!.url.queryParameters, {
      'animalId': '72',
      'status': 'COMPLETED',
      'from': from.toIso8601String(),
      'to': to.toIso8601String(),
      'page': '1',
      'size': '5',
    });
    expect(seen!.headers['authorization'], 'Bearer test-access-token');
    expect(history.content.single.assessmentId, 109);
    expect(history.page, 0);
    expect(history.totalElements, 1);
  });

  test('ML assessment history rejects an inverted date range', () async {
    var requests = 0;
    final client = _client((_) async {
      requests++;
      return http.Response('{}', 200);
    });

    await expectLater(
      client.listMlAssessments(
        farmId: 7,
        from: DateTime.utc(2026, 12, 2),
        to: DateTime.utc(2026, 12, 1),
      ),
      throwsA(
        isA<HerdGuardianApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          400,
        ),
      ),
    );
    expect(requests, 0);
  });

  test('SmartResponse notification APIs preserve pagination, auth and lifecycle paths', () async {
    final requests = <http.Request>[];
    final client = _client((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/notifications/801/read')) {
        expect(request.method, 'POST');
        return http.Response(
          jsonEncode(_notificationJson(readAt: '2026-12-01T10:05:00Z')),
          200,
        );
      }
      expect(request.method, 'GET');
      expect(request.url.queryParameters, {'page': '1', 'size': '20'});
      return http.Response(jsonEncode(_pageJson([_notificationJson()])), 200);
    });

    final notifications = await client.listSmartResponseNotifications(
      farmId: 7,
      page: 1,
    );
    final history = await client.listAlertNotificationHistory(
      farmId: 7,
      alertId: 501,
      page: 1,
    );
    final updated = await client.markSmartResponseNotificationRead(
      farmId: 7,
      notificationId: 801,
    );

    expect(requests.map((request) => request.url.path), [
      '/api/farms/7/smart-response/notifications',
      '/api/farms/7/smart-response/alerts/501/notifications',
      '/api/farms/7/smart-response/notifications/801/read',
    ]);
    expect(
      requests.every(
        (request) =>
            request.headers['authorization'] == 'Bearer test-access-token',
      ),
      isTrue,
    );
    expect(notifications.content.single.channel, 'IN_APP');
    expect(history.content.single.confirmedDeliveredAt, isNull);
    expect(updated.readAt, DateTime.utc(2026, 12, 1, 10, 5));
  });

  test(
    'acknowledge and resolve send an optional note to lifecycle endpoints',
    () async {
      final requests = <http.Request>[];
      final client = _client((request) async {
        requests.add(request);
        final state = request.url.path.endsWith('/resolve')
            ? 'RESOLVED'
            : 'ACKNOWLEDGED';
        return http.Response(jsonEncode(_alertJson(state: state)), 200);
      });

      final acknowledged = await client.acknowledgeAlert(
        farmId: 7,
        alertId: 501,
        note: '  Farmer reviewed  ',
      );
      final resolved = await client.resolveAlert(farmId: 7, alertId: 501);

      expect(requests.map((request) => request.method), ['POST', 'POST']);
      expect(requests.map((request) => request.url.path), [
        '/api/farms/7/herd-guardian/alerts/501/acknowledge',
        '/api/farms/7/herd-guardian/alerts/501/resolve',
      ]);
      expect(jsonDecode(requests.first.body), {'note': 'Farmer reviewed'});
      expect(requests.last.body, isEmpty);
      expect(acknowledged.state, 'ACKNOWLEDGED');
      expect(resolved.state, 'RESOLVED');
    },
  );

  test(
    'maps authorization, missing resource, conflicts and server errors',
    () async {
      var unauthorizedCallbacks = 0;
      for (final status in [401, 403, 404, 409, 503]) {
        final client = _client(
          (_) async => http.Response('{}', status),
          onUnauthorized: () => unauthorizedCallbacks++,
        );
        await expectLater(
          client.getAlert(farmId: 7, alertId: 501),
          throwsA(
            isA<HerdGuardianApiException>().having(
              (error) => error.statusCode,
              'statusCode',
              status,
            ),
          ),
        );
      }
      expect(unauthorizedCallbacks, 1);
    },
  );

  test('rejects invalid pagination and handles missing credentials and network errors', () async {
    var requests = 0;
    final invalid = _client((_) async {
      requests++;
      return http.Response('{}', 200);
    });
    await expectLater(
      invalid.listActiveAlerts(farmId: 7, size: 101),
      throwsA(
        isA<HerdGuardianApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          400,
        ),
      ),
    );

    var unauthorizedCallbacks = 0;
    final noToken = HerdGuardianApiClient(
      baseUrl: 'http://api.test',
      accessTokenProvider: () => null,
      onUnauthorized: () => unauthorizedCallbacks++,
      client: MockClient((_) async {
        requests++;
        return http.Response('{}', 200);
      }),
    );
    final networkError = _client(
      (_) async => throw http.ClientException('private connection detail'),
    );
    final pending = Completer<http.Response>();
    final timeout = HerdGuardianApiClient(
      baseUrl: 'http://api.test',
      accessTokenProvider: () => 'test-access-token',
      timeout: const Duration(milliseconds: 1),
      client: MockClient((_) => pending.future),
    );

    await expectLater(
      noToken.listActiveAlerts(farmId: 7),
      throwsA(isA<HerdGuardianApiException>()),
    );
    await expectLater(
      networkError.listActiveAlerts(farmId: 7),
      throwsA(
        isA<HerdGuardianApiException>().having(
          (error) => error.message,
          'safe network message',
          isNot(contains('private connection detail')),
        ),
      ),
    );
    await expectLater(
      timeout.listActiveAlerts(farmId: 7),
      throwsA(
        isA<HerdGuardianApiException>().having(
          (error) => error.message,
          'timeout message',
          contains('timed out'),
        ),
      ),
    );
    expect(requests, 0);
    expect(unauthorizedCallbacks, 1);
  });
}

HerdGuardianApiClient _client(
  Future<http.Response> Function(http.Request) handler, {
  void Function()? onUnauthorized,
}) {
  return HerdGuardianApiClient(
    baseUrl: 'http://api.test/',
    accessTokenProvider: () => 'test-access-token',
    client: MockClient(handler),
    onUnauthorized: onUnauthorized,
  );
}

Map<String, Object?> _baselineJson() => {
  'farmId': 7,
  'animalId': 72,
  'algorithmVersion': 'v1',
  'status': 'READY',
  'windowStart': '2026-09-02T10:00:00Z',
  'windowEnd': '2026-12-01T10:00:00Z',
  'latestMeasurementAt': '2026-12-01T10:00:00Z',
  'createdAt': '2026-12-01T10:00:01Z',
  'updatedAt': '2026-12-01T10:00:01Z',
  'metrics': [
    {
      'metric': 'TEMPERATURE_C',
      'unit': '°C',
      'utcHour': null,
      'categoryValue': null,
      'sampleCount': 10,
      'occurrenceCount': 0,
      'status': 'READY',
      'confidence': 'LOW',
      'confidenceBasis': 'SAMPLE_COUNT_ONLY',
      'median': 38.2,
      'medianAbsoluteDeviation': 0.1,
      'expectedLowerBound': 37.9,
      'expectedUpperBound': 38.5,
      'centerLatitude': null,
      'centerLongitude': null,
    },
  ],
};

Map<String, Object?> _detectionJson() => {
  'detectionId': 91,
  'readingId': 44,
  'eventUuid': 'event-44',
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'category': 'TEMPERATURE_DEVIATION',
  'observedValue': '40.5',
  'unit': '°C',
  'expectedMedian': 38.2,
  'expectedLowerBound': 37.9,
  'expectedUpperBound': 38.5,
  'deviationMagnitude': 2.3,
  'severity': 'HIGH',
  'confidence': 'LOW',
  'supportingSampleCount': 10,
  'measuredAt': '2026-12-01T10:00:00Z',
  'detectedAt': '2026-12-01T10:00:02Z',
  'historical': false,
  'explanation': 'Observed temperature exceeded the baseline range.',
  'source': 'RULE_BASED',
  'mlAssessment': null,
};

Map<String, Object?> _mlAssessmentJson() => {
  'assessmentId': 109,
  'readingId': 44,
  'eventUuid': 'event-44',
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'assignmentId': 24,
  'status': 'COMPLETED',
  'failureCode': null,
  'modelVersion': 'if-v1-0123456789abcdef',
  'anomalyScore': 0.42,
  'riskCategory': 'ANOMALOUS_PATTERN',
  'featureDeviations': [],
  'explanation': 'Unusual pattern, not a diagnosis.',
  'dataOrigin': 'PHYSICAL',
  'trainingDataOrigin': 'PHYSICAL',
  'trainingDatasetVersion': 'sha256:${List.filled(64, 'b').join()}',
  'trainingSampleCount': 100,
  'calibratedProbability': false,
  'modelTrainedAt': '2026-11-30T10:00:00.000Z',
  'trainingPeriodStart': '2026-11-01T10:00:00.000Z',
  'trainingPeriodEnd': '2026-11-29T10:00:00.000Z',
  'measuredAt': '2026-12-01T10:00:00.000Z',
  'receivedAt': '2026-12-01T10:00:01.000Z',
  'assessedAt': '2026-12-01T10:00:02.000Z',
};

Map<String, Object?> _alertJson({String state = 'ACTIVE'}) => {
  'alertId': 501,
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'state': state,
  'createdAt': '2026-12-01T10:00:02Z',
  'acknowledgedAt': state == 'ACKNOWLEDGED' ? '2026-12-01T10:05:00Z' : null,
  'resolvedAt': state == 'RESOLVED' ? '2026-12-01T11:00:00Z' : null,
  'evidence': _detectionJson(),
  'supportingDetectionCount': 2,
  'responses': [],
};

Map<String, Object?> _notificationJson({String? readAt}) => {
  'notificationId': 801,
  'farmId': 7,
  'alertId': 501,
  'channel': 'IN_APP',
  'status': 'AVAILABLE',
  'escalationStep': 0,
  'scheduledAt': '2026-12-01T10:00:02.000Z',
  'nextAttemptAt': '2026-12-01T10:00:02.000Z',
  'createdAt': '2026-12-01T10:00:02.000Z',
  'readAt': readAt,
  'confirmedDeliveredAt': null,
  'attemptCount': 0,
  'attempts': [],
};

Map<String, Object?> _pageJson(List<Map<String, Object?>> content) => {
  'content': content,
  'page': 0,
  'size': 20,
  'totalElements': content.length,
  'totalPages': content.isEmpty ? 0 : 1,
  'first': true,
  'last': true,
};
