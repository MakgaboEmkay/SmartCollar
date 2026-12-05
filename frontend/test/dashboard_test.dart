import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/data/models.dart';
import 'package:smartcollar_frontend/data/smartcollar_api.dart';
import 'package:smartcollar_frontend/features/farmer_dashboard_screen.dart';

void main() {
  test(
    'dashboard DTO parses the backend collar wrapper and nullable readings',
    () {
      final dashboard = FarmDashboard.fromJson({
        'farm': {'id': 5, 'name': 'Green Valley'},
        'telemetryStaleAfterSeconds': 900,
        'animals': [
          {'id': 11, 'farmId': 5, 'tagIdentifier': 'TAG-11'},
        ],
        'collars': [
          {
            'collar': {
              'id': 21,
              'animalId': 11,
              'active': true,
              'deviceIdentifier': 'COLLAR-21',
            },
            'latestTelemetry': {
              'measuredAt': '2026-12-05T08:30:00Z',
              'receivedAt': '2026-12-05T08:31:00Z',
              'temperatureC': 38.2,
              'heartbeatBpm': null,
              'movementSteps': null,
              'dataOrigin': 'PHYSICAL',
            },
          },
        ],
        'activeAlerts': [],
        'recentAlertHistory': [],
        'activeAlertsTruncated': false,
        'alertHistoryTruncated': false,
      });

      expect(dashboard.collars.single.id, 21);
      expect(dashboard.collars.single.latestTelemetry?.temperatureC, 38.2);
      expect(dashboard.collars.single.latestTelemetry?.heartbeatBpm, isNull);
      expect(dashboard.collars.single.latestTelemetry?.movementSteps, isNull);
    },
  );

  testWidgets('selection updates cards and missing metrics stay unavailable', (
    tester,
  ) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: FarmerDashboardScreen(api: api, onSignOut: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('37.8 °C'), findsWidgets);
    expect(find.text('72 BPM'), findsWidgets);
    expect(find.text('640 steps'), findsWidgets);

    await tester.tap(find.text('TAG-22').first);
    await tester.pumpAndSettle();

    expect(find.text('39.1 °C'), findsWidgets);
    expect(find.text('Unavailable'), findsWidgets);
    expect(find.text('HIGH'), findsWidgets);

    await tester.tap(find.text('TAG-33').first);
    await tester.pumpAndSettle();

    expect(find.text('Unknown · stale'), findsOneWidget);
    expect(find.text('Stale telemetry'), findsWidgets);
    expect(find.text('Healthy'), findsNothing);
  });

  testWidgets(
    'small layout remains renderable with a mobile navigation drawer',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: FarmerDashboardScreen(
            api: _FakeDashboardSource(),
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Herd at a glance'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.text('Monitored herd'), findsWidgets);
    },
  );

  testWidgets('Collar Simulation navigation invokes the app route', (
    tester,
  ) async {
    var openedSimulation = false;
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: FarmerDashboardScreen(
          api: _FakeDashboardSource(),
          onSignOut: () {},
          onOpenSimulation: () => openedSimulation = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Collar Simulation'));
    expect(openedSimulation, isTrue);
  });

  testWidgets('Sensor Scanners navigation invokes the app route', (
    tester,
  ) async {
    var openedScanners = false;
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: FarmerDashboardScreen(
          api: _FakeDashboardSource(),
          onSignOut: () {},
          onOpenScanners: () => openedScanners = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sensor Scanners'));
    expect(openedScanners, isTrue);
  });

  testWidgets('Collar Troubleshooting navigation invokes the app route', (
    tester,
  ) async {
    var openedTroubleshooting = false;
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: FarmerDashboardScreen(
          api: _FakeDashboardSource(),
          onSignOut: () {},
          onOpenTroubleshooting: () => openedTroubleshooting = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Collar Troubleshooting'));
    expect(openedTroubleshooting, isTrue);
  });
}

class _FakeDashboardSource implements DashboardSource {
  final _dashboard = FarmDashboard.fromJson({
    'farm': {'id': 5, 'name': 'Green Valley'},
    'telemetryStaleAfterSeconds': 900,
    'animals': [
      {'id': 11, 'farmId': 5, 'tagIdentifier': 'TAG-11', 'name': 'Mila'},
      {'id': 12, 'farmId': 5, 'tagIdentifier': 'TAG-22', 'name': 'Nala'},
      {'id': 13, 'farmId': 5, 'tagIdentifier': 'TAG-33', 'name': 'Dina'},
    ],
    'collars': [
      {
        'collar': {
          'id': 21,
          'animalId': 11,
          'active': true,
          'deviceIdentifier': 'COLLAR-21',
          'name': 'Collar 21',
        },
        'latestTelemetry': {
          'measuredAt': DateTime.now().toUtc().toIso8601String(),
          'receivedAt': DateTime.now().toUtc().toIso8601String(),
          'temperatureC': 37.8,
          'heartbeatBpm': 72,
          'movementSteps': 640,
          'gpsFixStatus': 'NO_FIX',
          'dataOrigin': 'PHYSICAL',
          'loraCommunicationStatus': 'CONNECTED',
        },
      },
      {
        'collar': {
          'id': 22,
          'animalId': 12,
          'active': true,
          'deviceIdentifier': 'COLLAR-22',
        },
        'latestTelemetry': {
          'measuredAt': DateTime.now().toUtc().toIso8601String(),
          'receivedAt': DateTime.now().toUtc().toIso8601String(),
          'temperatureC': 39.1,
          'heartbeatBpm': null,
          'movementSteps': null,
          'gpsFixStatus': 'NO_FIX',
          'dataOrigin': 'SIMULATED',
        },
      },
      {
        'collar': {
          'id': 23,
          'animalId': 13,
          'active': true,
          'deviceIdentifier': 'COLLAR-23',
        },
        'latestTelemetry': {
          'measuredAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 2))
              .toIso8601String(),
          'receivedAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 2))
              .toIso8601String(),
          'temperatureC': 38.1,
          'heartbeatBpm': 76,
          'movementSteps': 500,
          'gpsFixStatus': 'NO_FIX',
          'dataOrigin': 'PHYSICAL',
        },
      },
    ],
    'activeAlerts': [
      {
        'alertId': 81,
        'animalId': 12,
        'collarId': 22,
        'state': 'ACTIVE',
        'category': 'TEMPERATURE',
        'severity': 'HIGH',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'measuredAt': DateTime.now().toUtc().toIso8601String(),
        'historical': false,
        'source': 'STATISTICAL',
        'explanation': 'Persisted elevated temperature alert.',
      },
    ],
    'recentAlertHistory': [],
    'activeAlertsTruncated': false,
    'alertHistoryTruncated': false,
  });

  @override
  Future<List<Farm>> getFarms() async => const [
        Farm(id: 5, name: 'Green Valley'),
      ];

  @override
  Future<FarmDashboard> getDashboard(int farmId) async => _dashboard;

  @override
  Future<List<MlAssessment>> getMlAssessments(
    int farmId, {
    int? animalId,
  }) async {
    return const [
      MlAssessment(
        animalId: 11,
        status: 'COMPLETED',
        modelVersion: 'model-test',
        riskCategory: 'LOW',
        explanation: 'Assessment from test fixture.',
      ),
    ];
  }

  @override
  Future<TelemetryPage> getTelemetryHistory({
    required int farmId,
    required int collarId,
    required DateTime from,
    required DateTime to,
  }) async {
    final reading = _dashboard.collars
        .firstWhere((collar) => collar.id == collarId)
        .latestTelemetry;
    return TelemetryPage(
      content: reading == null ? const [] : [reading, reading],
      totalPages: 1,
      totalElements: reading == null ? 0 : 2,
    );
  }

  @override
  Future<AlertDetail> getAlertDetail(int farmId, int alertId) async =>
      const AlertDetail(
        alertId: 81,
        state: 'ACTIVE',
        supportingDetectionCount: 1,
      );

  @override
  Future<List<SmartResponseNotification>> getAlertNotifications(
    int farmId,
    int alertId,
  ) async =>
      const [];
}
