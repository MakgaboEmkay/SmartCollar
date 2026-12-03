import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/features/monitoring/data/monitoring_models.dart';

void main() {
  group('TelemetryReadingResponse', () {
    test('parses exact backend fields and preserves historical assignment', () {
      final reading = TelemetryReadingResponse.fromJson(_readingJson());

      expect(reading.eventUuid, 'f47ac10b-58cc-4372-a567-0e02b2c3d479');
      expect(reading.measuredAt, DateTime.utc(2026, 3, 4, 3, 4, 5));
      expect(reading.receivedAt, DateTime.utc(2026, 3, 4, 3, 4, 6));
      expect(reading.animalAssignment?.animalId, 72);
      expect(reading.animalAssignment?.endedAt, isNull);
      expect(reading.gpsLatitude, -25.7461);
      expect(reading.gpsLongitude, 28.1881);
      expect(reading.activityPercent, 42.5);
      expect(reading.movementState, 'WALKING');
      expect(reading.temperatureC, 38.25);
      expect(reading.batteryPercent, 87.5);
      expect(reading.loraRssiDbm, -93);
      expect(reading.dataOrigin, 'SIMULATED');
      expect(reading.schemaVersion, 1);
      expect(reading.toJson(), _readingJson());
    });

    test('supports unassigned readings and null optional measurements', () {
      final reading = TelemetryReadingResponse.fromJson({
        ..._readingJson(),
        'animalAssignment': null,
        'gpsLatitude': null,
        'gpsLongitude': null,
        'gpsFixStatus': null,
        'activityPercent': null,
        'movementState': null,
        'temperatureC': null,
        'batteryPercent': null,
        'batteryCondition': null,
        'loraCommunicationStatus': null,
        'loraRssiDbm': null,
        'esp32Status': null,
      });

      expect(reading.animalAssignment, isNull);
      expect(reading.temperatureC, isNull);
      expect(reading.toJson()['animalAssignment'], isNull);
    });

    test('rejects invalid numbers and timestamps', () {
      expect(
        () => TelemetryReadingResponse.fromJson({
          ..._readingJson(),
          'temperatureC': '38.25',
        }),
        throwsFormatException,
      );
      expect(
        () => TelemetryReadingResponse.fromJson({
          ..._readingJson(),
          'measuredAt': 'not-a-timestamp',
        }),
        throwsFormatException,
      );
    });
  });

  test(
    'parses and serializes collar and animal DTOs including nullable fields',
    () {
      final collar = CollarResponse.fromJson(_collarJson());
      final animal = AnimalResponse.fromJson(_animalJson());

      expect(collar.animalId, 72);
      expect(collar.name, isNull);
      expect(collar.lastSeenAt, DateTime.utc(2026, 3, 4, 3, 4, 6));
      expect(collar.toJson(), _collarJson());

      expect(animal.dateOfBirth, DateTime.utc(2020, 2, 29));
      expect(animal.tagIdentifier, isNull);
      expect(animal.toJson(), _animalJson());
      expect(
        AnimalResponse.fromJson({..._animalJson(), 'dateOfBirth': null})
            .dateOfBirth,
        isNull,
      );
    },
  );

  test('parses gateway aggregates and rejected readings', () {
    final health = SimulatorGatewayHealthResponse.fromJson(
      _simulatorHealthJson(),
    );

    expect(health.collarId, 19);
    expect(health.farmId, 7);
    expect(health.gatewayMode, 'UNITY_SIMULATED');
    expect(health.gatewayType, 'SOFTWARE_SIMULATED');
    expect(health.gatewayId, 'a47ac10b-58cc-4372-a567-0e02b2c3d479');
    expect(health.connectivityState, 'CONNECTED');
    expect(health.connectedCollarCount, 2);
    expect(health.lastReportedAt, DateTime.utc(2026, 3, 4, 3, 4, 6));
    expect(health.queuedTelemetryCount, 4);
    expect(health.rejectedTelemetryCount, 1);
    expect(health.oldestPendingAt, DateTime.utc(2026, 3, 4, 2, 4, 6));
    expect(health.lastSuccessfulSyncAt, DateTime.utc(2026, 3, 4, 1, 4, 6));
    expect(health.gatewayPendingTelemetryCount, 7);
    expect(health.gatewayRejectedTelemetryCount, 3);
    expect(health.gatewayLocalEventCount, 5);
    expect(health.synchronizationFailureCount, 2);
    expect(health.canRetryRejectedReadings, isTrue);
    expect(health.rejectedReadings.single.collarId, 19);
    expect(health.rejectedReadings.single.status, 'REJECTED');
    expect(health.toJson(), _simulatorHealthJson());
  });

  test(
    'accepts simulator health reports from clients before timestamp extension',
    () {
      final oldHealth = SimulatorGatewayHealthResponse.fromJson({
        'collarId': 19,
        'farmId': 7,
        'gatewayMode': 'UNITY_SIMULATED',
        'lastReportedAt': '2026-03-04T03:04:06.000Z',
        'queuedTelemetryCount': 0,
        'rejectedTelemetryCount': 0,
      });

      expect(oldHealth.oldestPendingAt, isNull);
      expect(oldHealth.lastSuccessfulSyncAt, isNull);
    },
  );

  test('parses empty and populated pages with the backend page shape', () {
    final populated = MonitoringPageResponse<AnimalResponse>.fromJson(
      _pageJson(content: [_animalJson()]),
      itemFromJson: AnimalResponse.fromJson,
    );
    final empty = TelemetryHistoryResponse.fromJson(
      _pageJson(content: []),
      itemFromJson: TelemetryReadingResponse.fromJson,
    );

    expect(populated.content.single.id, 72);
    expect(populated.totalElements, 1);
    expect(empty.content, isEmpty);
    expect(empty.totalPages, 0);
    expect(
      empty.toJson(itemToJson: (reading) => reading.toJson()),
      _pageJson(content: []),
    );
  });
}

Map<String, Object?> _readingJson() => {
  'eventUuid': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
  'measuredAt': '2026-03-04T03:04:05.000Z',
  'receivedAt': '2026-03-04T03:04:06.000Z',
  'animalAssignment': {
    'assignmentId': 14,
    'animalId': 72,
    'startedAt': '2026-02-01T00:00:00.000Z',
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
  'name': null,
  'active': true,
  'lastSeenAt': '2026-03-04T03:04:06.000Z',
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-02T00:00:00.000Z',
};

Map<String, Object?> _animalJson() => {
  'id': 72,
  'farmId': 7,
  'name': 'Fern',
  'tagIdentifier': null,
  'species': 'Cattle',
  'breed': 'Nguni',
  'sex': 'FEMALE',
  'dateOfBirth': '2020-02-29',
  'notes': null,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-02T00:00:00.000Z',
};

Map<String, Object?> _simulatorHealthJson() => {
  'collarId': 19,
  'farmId': 7,
  'gatewayMode': 'UNITY_SIMULATED',
  'gatewayType': 'SOFTWARE_SIMULATED',
  'gatewayId': 'a47ac10b-58cc-4372-a567-0e02b2c3d479',
  'gatewayName': 'North paddock gateway',
  'connectivityState': 'CONNECTED',
  'connectedCollarCount': 2,
  'lastReportedAt': '2026-03-04T03:04:06.000Z',
  'queuedTelemetryCount': 4,
  'rejectedTelemetryCount': 1,
  'oldestPendingAt': '2026-03-04T02:04:06.000Z',
  'lastSuccessfulSyncAt': '2026-03-04T01:04:06.000Z',
  'gatewayPendingTelemetryCount': 7,
  'gatewayRejectedTelemetryCount': 3,
  'gatewayOldestPendingAt': '2026-03-04T01:00:00.000Z',
  'gatewayLastSuccessfulSyncAt': '2026-03-04T03:00:00.000Z',
  'gatewayLocalEventCount': 5,
  'synchronizationFailureCount': 2,
  'canRetryRejectedReadings': true,
  'rejectedReadings': [
    {
      'collarId': 19,
      'eventUuid': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
      'reasonCode': 'INVALID_MEASUREMENT',
      'status': 'REJECTED',
      'lastReportedAt': '2026-03-04T03:04:06.000Z',
    },
  ],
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
