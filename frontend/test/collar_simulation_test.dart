import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/data/models.dart';
import 'package:smartcollar_frontend/data/smartcollar_api.dart';
import 'package:smartcollar_frontend/features/collar_simulation_screen.dart';

void main() {
  testWidgets('shows backend readings and unavailable Unity state honestly', (
    tester,
  ) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: CollarSimulationScreen(
          api: api,
          onOpenDashboard: () {},
          onOpenScanners: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Interactive collar model'), findsOneWidget);
    expect(find.text('38.1 °C'), findsOneWidget);
    expect(find.text('70 BPM'), findsOneWidget);
    expect(find.text('800 steps'), findsOneWidget);
    expect(
      find.text('Unity model is available in the Flutter web build.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('selected animal shows stale readings as unknown',
      (tester) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: CollarSimulationScreen(
          api: api,
          onOpenDashboard: () {},
          onOpenScanners: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('TAG-22 · Nala').last);
    await tester.pumpAndSettle();

    expect(find.text('Stale · unknown'), findsOneWidget);
    expect(find.text('UNKNOWN'), findsWidgets);
    expect(find.text('37.2 °C'), findsNothing);
    expect(find.text('Healthy'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small layout remains renderable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: CollarSimulationScreen(
          api: _FakeDashboardSource(),
          onOpenDashboard: () {},
          onOpenScanners: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Collar Live Simulation'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeDashboardSource implements DashboardSource {
  final _dashboard = FarmDashboard.fromJson({
    'farm': {'id': 5, 'name': 'Green Valley'},
    'telemetryStaleAfterSeconds': 900,
    'animals': [
      {'id': 11, 'farmId': 5, 'tagIdentifier': 'TAG-11', 'name': 'Mila'},
      {'id': 12, 'farmId': 5, 'tagIdentifier': 'TAG-22', 'name': 'Nala'},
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
          'measuredAt': DateTime.now().toUtc().toIso8601String(),
          'receivedAt': DateTime.now().toUtc().toIso8601String(),
          'temperatureC': 38.1,
          'heartbeatBpm': 70,
          'movementSteps': 800,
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
          'measuredAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 2))
              .toIso8601String(),
          'receivedAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 2))
              .toIso8601String(),
          'temperatureC': 37.2,
          'heartbeatBpm': 64,
          'movementSteps': 420,
          'gpsFixStatus': 'NO_FIX',
          'dataOrigin': 'SIMULATED',
        },
      },
    ],
    'activeAlerts': [],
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
  }) async =>
      const [];

  @override
  Future<TelemetryPage> getTelemetryHistory({
    required int farmId,
    required int collarId,
    required DateTime from,
    required DateTime to,
  }) async =>
      const TelemetryPage(content: [], totalPages: 0, totalElements: 0);

  @override
  Future<AlertDetail> getAlertDetail(int farmId, int alertId) async =>
      const AlertDetail(
        alertId: 1,
        state: 'ACTIVE',
        supportingDetectionCount: 0,
      );

  @override
  Future<List<SmartResponseNotification>> getAlertNotifications(
    int farmId,
    int alertId,
  ) async =>
      const [];
}
