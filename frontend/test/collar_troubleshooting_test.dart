import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/data/models.dart';
import 'package:smartcollar_frontend/data/smartcollar_api.dart';
import 'package:smartcollar_frontend/features/collar_troubleshooting_screen.dart';

void main() {
  testWidgets('shows reported telemetry and diagnostic limits', (tester) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.text('Collar Troubleshooting'), findsWidgets);
    expect(find.text('Temperature sensor'), findsOneWidget);
    expect(find.text('Heartbeat sensor'), findsOneWidget);
    expect(find.text('Movement sensor'), findsOneWidget);
    expect(find.text('GPS location'), findsOneWidget);
    expect(find.text('Connected (reported)'), findsWidgets);
    expect(find.textContaining('No live hardware test'), findsOneWidget);
    expect(find.text('38.2 °C'), findsOneWidget);
    expect(find.text('72 BPM'), findsOneWidget);
    expect(find.text('640 steps'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stale and missing telemetry remain unknown', (tester) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('TAG-22 · Nala').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('STALE'), findsWidgets);
    expect(find.text('UNKNOWN'), findsWidgets);
    expect(
        find.textContaining('Last reported 40.1 °C · Stale'), findsOneWidget);
    expect(find.text('Healthy'), findsNothing);
    expect(find.text('Confirmed sensor failure'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refresh requests a new dashboard snapshot', (tester) async {
    final api = _FakeDashboardSource();
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    expect(api.dashboardRequests, 1);

    await tester.tap(find.byTooltip('Refresh telemetry from backend'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(api.dashboardRequests, 2);
    expect(find.textContaining('Last successful refresh'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a narrow screen without render exceptions', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(_FakeDashboardSource()));
    await tester.pumpAndSettle();

    expect(find.text('Connection overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _app(_FakeDashboardSource api) {
  return MaterialApp(
    home: CollarTroubleshootingScreen(
      api: api,
      onOpenDashboard: () {},
      onOpenSimulation: () {},
      onOpenScanners: () {},
      onSignOut: () {},
    ),
  );
}

class _FakeDashboardSource implements DashboardSource {
  int dashboardRequests = 0;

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
          'temperatureC': 38.2,
          'heartbeatBpm': 72,
          'movementSteps': 640,
          'activityPercent': 48.5,
          'gpsLatitude': -25.7479,
          'gpsLongitude': 28.2293,
          'gpsFixStatus': 'GPS_FIX',
          'batteryPercent': 84.0,
          'batteryCondition': 'NORMAL',
          'loraCommunicationStatus': 'CONNECTED',
          'loraRssiDbm': -72,
          'esp32Status': 'ONLINE',
          'dataOrigin': 'PHYSICAL',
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
        Farm(id: 5, name: 'Green Valley'),
      ];

  @override
  Future<FarmDashboard> getDashboard(int farmId) async {
    dashboardRequests++;
    return _dashboard;
  }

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
