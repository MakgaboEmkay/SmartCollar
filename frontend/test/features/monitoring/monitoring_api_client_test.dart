import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/monitoring/data/monitoring_api_client.dart';

void main() {
  group('MonitoringApiClient', () {
    test(
      'lists collars and animals using authenticated paginated requests',
      () async {
        final client = MonitoringApiClient(
          baseUrl: 'http://api.test/',
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient((request) async {
            expect(request.method, 'GET');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-access-token',
            );
            expect(request.headers['accept'], contains('application/json'));
            expect(request.url.queryParameters, {'page': '1', 'size': '15'});

            if (request.url.path.endsWith('/collars')) {
              return http.Response(
                jsonEncode(_pageJson(content: [_collarJson()])),
                200,
              );
            }
            expect(request.url.path, '/api/farms/7/animals');
            return http.Response(
              jsonEncode(_pageJson(content: [_animalJson()])),
              200,
            );
          }),
        );

        final collars = await client.listCollars(farmId: 7, page: 1, size: 15);
        final animals = await client.listAnimals(farmId: 7, page: 1, size: 15);

        expect(collars.content.single.id, 19);
        expect(animals.content.single.name, 'Fern');
      },
    );

    test(
      'gets latest telemetry and returns null for an empty latest response',
      () async {
        var requests = 0;
        final client = MonitoringApiClient(
          baseUrl: 'http://api.test',
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient((request) async {
            requests++;
            expect(
              request.url.path,
              '/api/farms/7/collars/19/telemetry/latest',
            );
            expect(
              request.headers['authorization'],
              'Bearer synthetic-access-token',
            );
            return requests == 1
                ? http.Response(jsonEncode(_readingJson()), 200)
                : http.Response('', 404);
          }),
        );

        final latest = await client.getLatestTelemetry(farmId: 7, collarId: 19);
        final missing = await client.getLatestTelemetry(
          farmId: 7,
          collarId: 19,
        );

        expect(latest?.eventUuid, 'f47ac10b-58cc-4372-a567-0e02b2c3d479');
        expect(latest?.animalAssignment?.animalId, 72);
        expect(missing, isNull);
      },
    );

    test(
      'gets authenticated simulator health and treats no report as unknown',
      () async {
        var requests = 0;
        final client = MonitoringApiClient(
          baseUrl: 'http://api.test',
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient((request) async {
            requests++;
            expect(request.method, 'GET');
            expect(
              request.url.path,
              '/api/farms/7/collars/19/simulator/health',
            );
            expect(
              request.headers['authorization'],
              'Bearer synthetic-access-token',
            );
            return requests == 1
                ? http.Response(
                    jsonEncode({
                      'collarId': 19,
                      'farmId': 7,
                      'gatewayMode': 'UNITY_SIMULATED',
                      'lastReportedAt': '2026-03-04T03:04:06.000Z',
                      'queuedTelemetryCount': 4,
                      'rejectedTelemetryCount': 1,
                      'oldestPendingAt': '2026-03-04T02:04:06.000Z',
                      'lastSuccessfulSyncAt': '2026-03-04T01:04:06.000Z',
                    }),
                    200,
                  )
                : http.Response('', 404);
          }),
        );

        final health = await client.getSimulatorGatewayHealth(
          farmId: 7,
          collarId: 19,
        );
        final missing = await client.getSimulatorGatewayHealth(
          farmId: 7,
          collarId: 19,
        );

        expect(health?.gatewayMode, 'UNITY_SIMULATED');
        expect(health?.queuedTelemetryCount, 4);
        expect(health?.rejectedTelemetryCount, 1);
        expect(health?.oldestPendingAt, DateTime.utc(2026, 3, 4, 2, 4, 6));
        expect(health?.lastSuccessfulSyncAt, DateTime.utc(2026, 3, 4, 1, 4, 6));
        expect(missing, isNull);
      },
    );

    test(
      'requests an authenticated retry for the exact gateway reading',
      () async {
        final client = MonitoringApiClient(
          baseUrl: 'http://api.test',
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(
              request.url.path,
              '/api/farms/7/simulated-gateways/'
              'a47ac10b-58cc-4372-a567-0e02b2c3d479/collars/19/'
              'rejected-events/f47ac10b-58cc-4372-a567-0e02b2c3d479/retry',
            );
            expect(
              request.headers['authorization'],
              'Bearer synthetic-access-token',
            );
            expect(request.body, isEmpty);
            return http.Response(
              jsonEncode({
                'commandId': 'c47ac10b-58cc-4372-a567-0e02b2c3d479',
                'eventUuid': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
                'status': 'PENDING',
                'requestedAt': '2026-03-04T03:04:06.000Z',
              }),
              202,
            );
          }),
        );

        final command = await client.requestRejectedReadingRetry(
          farmId: 7,
          gatewayId: 'a47ac10b-58cc-4372-a567-0e02b2c3d479',
          collarId: 19,
          eventUuid: 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
        );

        expect(command.status, 'PENDING');
        expect(command.eventUuid, 'f47ac10b-58cc-4372-a567-0e02b2c3d479');
        expect(command.requestedAt, DateTime.utc(2026, 3, 4, 3, 4, 6));
      },
    );

    test('encodes date-time query values and parses empty history', () async {
      final from = DateTime.parse('2026-03-04T05:04:05+02:00');
      final to = DateTime.parse('2026-03-04T06:04:05+02:00');
      final client = MonitoringApiClient(
        baseUrl: 'http://api.test',
        accessTokenProvider: () => 'synthetic-access-token',
        client: MockClient((request) async {
          expect(request.url.path, '/api/farms/7/collars/19/telemetry');
          expect(request.url.queryParameters, {
            'from': '2026-03-04T03:04:05.000Z',
            'to': '2026-03-04T04:04:05.000Z',
            'page': '2',
            'size': '10',
          });
          expect(request.url.query, contains('%3A'));
          return http.Response(jsonEncode(_pageJson(content: [])), 200);
        }),
      );

      final response = await client.getTelemetryHistory(
        farmId: 7,
        collarId: 19,
        from: from,
        to: to,
        page: 2,
        size: 10,
      );

      expect(response.content, isEmpty);
      expect(response.totalElements, 0);
      expect(response.page, 0);
    });

    test(
      'rejects invalid date ranges and pagination before sending requests',
      () async {
        var requests = 0;
        final client = MonitoringApiClient(
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient((_) async {
            requests++;
            return http.Response('{}', 200);
          }),
        );

        await expectLater(
          client.getTelemetryHistory(
            farmId: 7,
            collarId: 19,
            from: DateTime.utc(2026, 3, 5),
            to: DateTime.utc(2026, 3, 4),
          ),
          throwsA(
            isA<MonitoringApiException>().having(
              (error) => error.statusCode,
              'statusCode',
              400,
            ),
          ),
        );
        await expectLater(
          client.listCollars(farmId: 7, size: 101),
          throwsA(isA<MonitoringApiException>()),
        );
        expect(requests, 0);
      },
    );

    test('maps unauthorized and forbidden responses without exposing server details', () async {
      var unauthorizedCallbacks = 0;
      final unauthorized = _clientWith(
        401,
        onUnauthorized: () => unauthorizedCallbacks++,
      );
      final forbidden = _clientWith(403);

      await expectLater(
        unauthorized.listAnimals(farmId: 7),
        throwsA(
          isA<MonitoringApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having(
                (error) => error.message,
                'safe message',
                isNot(contains('internal backend detail')),
              ),
        ),
      );
      await expectLater(
        forbidden.listAnimals(farmId: 7),
        throwsA(
          isA<MonitoringApiException>()
              .having((error) => error.statusCode, 'statusCode', 403)
              .having(
                (error) => error.message,
                'message',
                contains('permission'),
              ),
        ),
      );
      expect(unauthorizedCallbacks, 1);
    });

    test('maps validation and server errors to safe messages', () async {
      final badRequest = _clientWith(400);
      final serverError = _clientWith(503);

      await expectLater(
        badRequest.listCollars(farmId: 7),
        throwsA(
          isA<MonitoringApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            400,
          ),
        ),
      );
      await expectLater(
        serverError.listCollars(farmId: 7),
        throwsA(
          isA<MonitoringApiException>()
              .having((error) => error.statusCode, 'statusCode', 503)
              .having(
                (error) => error.message,
                'message',
                contains('temporarily unavailable'),
              ),
        ),
      );
    });

    test(
      'maps missing credentials and network and timeout failures safely',
      () async {
        var requests = 0;
        var unauthorizedCallbacks = 0;
        final missingCredentials = MonitoringApiClient(
          accessTokenProvider: () => null,
          onUnauthorized: () => unauthorizedCallbacks++,
          client: MockClient((_) async {
            requests++;
            return http.Response('{}', 200);
          }),
        );
        final networkFailure = MonitoringApiClient(
          accessTokenProvider: () => 'synthetic-access-token',
          client: MockClient(
            (_) async => throw http.ClientException('private network detail'),
          ),
        );
        final pendingResponse = Completer<http.Response>();
        final timeout = MonitoringApiClient(
          accessTokenProvider: () => 'synthetic-access-token',
          timeout: const Duration(milliseconds: 1),
          client: MockClient((_) => pendingResponse.future),
        );

        await expectLater(
          missingCredentials.listAnimals(farmId: 7),
          throwsA(
            isA<MonitoringApiException>().having(
              (error) => error.statusCode,
              'statusCode',
              401,
            ),
          ),
        );
        await expectLater(
          networkFailure.listAnimals(farmId: 7),
          throwsA(
            isA<MonitoringApiException>().having(
              (error) => error.message,
              'safe message',
              isNot(contains('private network detail')),
            ),
          ),
        );
        await expectLater(
          timeout.listAnimals(farmId: 7),
          throwsA(
            isA<MonitoringApiException>().having(
              (error) => error.message,
              'message',
              contains('timed out'),
            ),
          ),
        );
        expect(requests, 0);
        expect(unauthorizedCallbacks, 1);
      },
    );
  });
}

MonitoringApiClient _clientWith(
  int statusCode, {
  void Function()? onUnauthorized,
}) {
  return MonitoringApiClient(
    accessTokenProvider: () => 'synthetic-access-token',
    onUnauthorized: onUnauthorized,
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'title': 'Backend error',
          'detail': 'internal backend detail',
        }),
        statusCode,
        headers: {'content-type': 'application/problem+json'},
      ),
    ),
  );
}

Map<String, Object?> _readingJson() => {
  'eventUuid': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
  'measuredAt': '2026-03-04T03:04:05Z',
  'receivedAt': '2026-03-04T03:04:06Z',
  'animalAssignment': {
    'assignmentId': 14,
    'animalId': 72,
    'startedAt': '2026-02-01T00:00:00Z',
    'endedAt': null,
  },
  'gpsLatitude': -25.7461,
  'gpsLongitude': 28.1881,
  'gpsFixStatus': 'FIX_3D',
  'activityPercent': 42.5,
  'movementState': 'WALKING',
  'temperatureC': 38.25,
  'batteryPercent': 87.5,
  'batteryCondition': 'NORMAL',
  'loraCommunicationStatus': 'CONNECTED',
  'loraRssiDbm': -93,
  'esp32Status': 'OK',
  'dataOrigin': 'SIMULATED',
  'schemaVersion': 1,
};

Map<String, Object?> _collarJson() => {
  'id': 19,
  'farmId': 7,
  'animalId': 72,
  'collarType': 'SIMULATED',
  'deviceIdentifier': 'collar-19',
  'name': 'Field collar',
  'active': true,
  'lastSeenAt': '2026-03-04T03:04:06Z',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-02T00:00:00Z',
};

Map<String, Object?> _animalJson() => {
  'id': 72,
  'farmId': 7,
  'name': 'Fern',
  'tagIdentifier': 'C-72',
  'species': 'Cattle',
  'breed': 'Nguni',
  'sex': 'FEMALE',
  'dateOfBirth': '2020-02-29',
  'notes': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-02T00:00:00Z',
};

Map<String, Object?> _pageJson({required List<Map<String, Object?>> content}) =>
    {
      'content': content,
      'page': 0,
      'size': 20,
      'totalElements': content.length,
      'totalPages': content.isEmpty ? 0 : 1,
      'first': true,
      'last': true,
    };
