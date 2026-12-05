import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/data/models.dart';
import 'package:smartcollar_frontend/data/smartcollar_api.dart';
import 'package:smartcollar_frontend/features/sensor_scanners_screen.dart';

void main() {
  testWidgets('renders each supported telemetry scanner from backend data', (
    tester,
  ) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: SensorScannersScreen(
          api: api,
          onOpenDashboard: () {},
          onOpenSimulation: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final scanner in [
      'Temperature Scanner',
      'Heartbeat Scanner',
      'Movement Steps Scanner',
      'Activity Scanner',
      'GPS Location Scanner',
      'Battery Scanner',
      'LoRa Signal Scanner',
      'ESP32 Status Scanner',
    ]) {
      expect(find.text(scanner), findsOneWidget);
    }

    expect(find.text('38.3 °C'), findsWidgets);
    expect(find.text('72 BPM'), findsWidgets);
    expect(find.text('645 steps'), findsWidgets);
    expect(find.text('42.5 %'), findsOneWidget);
    expect(find.text('GPS fix confirmed'), findsOneWidget);
    expect(find.text('ONLINE'), findsOneWidget);
    expect(find.text('Rumen pH Scanner'), findsNothing);
    expect(api.historyCollarIds, [31]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'animal selection refreshes history and stale fields stay unknown', (
    tester,
  ) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: SensorScannersScreen(
          api: api,
          onOpenDashboard: () {},
          onOpenSimulation: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('TAG-22 · Nala').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(api.historyCollarIds.last, 32);
    expect(find.text('UNKNOWN · reading is stale'), findsWidgets);
    expect(find.text('40.1 °C'), findsNothing);
    expect(find.text('UNKNOWN'), findsWidgets);
    expect(find.text('Unavailable'), findsWidgets);
    expect(find.text('Healthy'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history range changes issue a fresh history request', (
    tester,
  ) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: SensorScannersScreen(
          api: api,
          onOpenDashboard: () {},
          onOpenSimulation: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byType(DropdownButtonFormField<ScannerHistoryRange>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 days').last);
    await tester.pumpAndSettle();

    expect(api.historyCollarIds, [31, 31]);
    expect(api.historyFrom.last.difference(api.historyTo.last).inDays, -7);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small scanner layout remains renderable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: SensorScannersScreen(
          api: _FakeDashboardSource(),
          onOpenDashboard: () {},
          onOpenSimulation: () {},
          onOpenTroubleshooting: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sensor readings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeDashboardSource implements DashboardSource {
  final List<int> historyCollarIds = [];
  final List<DateTime> historyFrom = [];
  final List<DateTime> historyTo = [];

  final _dashboard = FarmDashboard.fromJson({
    'farm': {'id': 7, 'name': 'North Farm'},
    'telemetryStaleAfterSeconds': 900,
    'animals': [
      {'id': 11, 'farmId': 7, 'tagIdentifier': 'TAG-11', 'name': 'Mila'},
      {'id': 12, 'farmId': 7, 'tagIdentifier': 'TAG-22', 'name': 'Nala'},
    ],
    'collars': [
      {
        'collar': {
          'id': 31,
          'animalId': 11,
          'active': true,
          'deviceIdentifier': 'COLLAR-31',
        },
        'latestTelemetry': {
          'measuredAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
          'receivedAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
          'temperatureC': 38.3,
          'heartbeatBpm': 72,
          'movementSteps': 645,
          'activityPercent': 42.5,
          'movementState': 'WALKING',
          'gpsLatitude': -25.7479,
          'gpsLongitude': 28.2293,
          'gpsFixStatus': 'GPS_FIX',
          'batteryPercent': 82.0,
          'batteryCondition': 'NORMAL',
          'loraCommunicationStatus': 'CONNECTED',
          'loraRssiDbm': -72,
          'esp32Status': 'ONLINE',
          'dataOrigin': 'PHYSICAL',
        },
      },
      {
        'collar': {
          'id': 32,
          'animalId': 12,
          'active': true,
          'deviceIdentifier': 'COLLAR-32',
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
          'temperatureC': 40.1,
          'heartbeatBpm': null,
          'movementSteps': null,
          'activityPercent': null,
          'gpsFixStatus': 'NO_FIX',
          'batteryPercent': null,
          'loraCommunicationStatus': 'DISCONNECTED',
          'loraRssiDbm': null,
          'esp32Status': null,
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
        Farm(id: 7, name: 'North Farm'),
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
  }) async {
    historyCollarIds.add(collarId);
    historyFrom.add(from);
    historyTo.add(to);
    final reading = _dashboard.collars
        .firstWhere((collar) => collar.id == collarId)
        .latestTelemetry;
    return TelemetryPage(
      content: reading == null ? const [] : [reading, reading],
      totalPages: reading == null ? 0 : 1,
      totalElements: reading == null ? 0 : 2,
    );
  }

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
