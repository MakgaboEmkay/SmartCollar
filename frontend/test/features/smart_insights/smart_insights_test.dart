import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/core/theme/app_theme.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_api_client.dart';
import 'package:smartcollar_frontend/features/smart_insights/application/smart_insights_controller.dart';
import 'package:smartcollar_frontend/features/smart_insights/data/smart_insights_api_client.dart';
import 'package:smartcollar_frontend/features/smart_insights/data/smart_insights_models.dart';
import 'package:smartcollar_frontend/features/smart_insights/presentation/smart_insights_dashboard_screen.dart';

void main() {
  test(
    'parses analytics response with nullable metrics and distinct origins',
    () {
      final response = SmartInsightsResponse.fromJson(_overviewJson());

      expect(response.farmId, 17);
      expect(response.from, DateTime.utc(2026, 5, 1));
      expect(response.telemetry.map((item) => item.dataOrigin), [
        'PHYSICAL',
        'SIMULATED',
      ]);
      expect(response.telemetry.first.averageTemperatureC, 38.1);
      expect(response.telemetry.last.averageTemperatureC, isNull);
      expect(response.smartCare.overdueRemindersAsOfPeriodEnd, 2);
      expect(response.mlAssessments.first.averageAnomalyScore, 0.42);
      expect(response.smartResponseIncidents.single.incidentCount, 1);
    },
  );

  test(
    'uses authenticated analytics and CSV endpoints with exact filters',
    () async {
      final requests = <http.Request>[];
      final client = SmartInsightsApiClient(
        baseUrl: 'https://api.example.test/',
        accessTokenProvider: () => 'test-token',
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/report.csv')) {
            return http.Response(
              'farm,Example Farm\nperiod,2026-05-01,2026-05-30\n',
              200,
              headers: {'content-type': 'text/csv;charset=UTF-8'},
            );
          }
          return http.Response(
            jsonEncode(_overviewJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final from = DateTime(2026, 5, 1);
      final to = DateTime(2026, 5, 30);
      final response = await client.getOverview(
        farmId: 17,
        from: from,
        to: to,
        dataOrigin: 'ALL',
      );
      final csv = await client.exportCsv(
        farmId: 17,
        from: from,
        to: to,
        dataOrigin: 'ALL',
      );

      expect(response.farmName, 'Example Farm');
      expect(csv, contains('period,2026-05-01,2026-05-30'));
      expect(requests, hasLength(2));
      expect(requests.first.url.path, '/api/farms/17/smart-insights');
      expect(requests.first.url.queryParameters, {
        'from': '2026-05-01',
        'to': '2026-05-30',
        'dataOrigin': 'ALL',
      });
      expect(requests.last.url.path, '/api/farms/17/smart-insights/report.csv');
      expect(
        requests.every(
          (request) => request.headers['authorization'] == 'Bearer test-token',
        ),
        isTrue,
      );
      expect(requests.last.headers['accept'], 'text/csv');
    },
  );

  test('rejects a response for a different farm or period', () async {
    final json = _overviewJson()..['farmId'] = 999;
    final client = SmartInsightsApiClient(
      baseUrl: 'https://api.example.test',
      accessTokenProvider: () => 'test-token',
      client: MockClient((_) async => http.Response(jsonEncode(json), 200)),
    );

    await expectLater(
      client.getOverview(
        farmId: 17,
        from: DateTime(2026, 5, 1),
        to: DateTime(2026, 5, 30),
        dataOrigin: 'ALL',
      ),
      throwsA(isA<SmartInsightsApiException>()),
    );
  });

  test(
    'controller enforces 366-day maximum and refreshes selected filters',
    () async {
      var insightsRequests = 0;
      final farmClient = FarmApiClient(
        baseUrl: 'https://api.example.test',
        accessTokenProvider: () => 'test-token',
        client: MockClient(
          (_) async => http.Response(jsonEncode(_farmPage(ids: [17, 18])), 200),
        ),
      );
      final insightsClient = SmartInsightsApiClient(
        baseUrl: 'https://api.example.test',
        accessTokenProvider: () => 'test-token',
        client: MockClient((request) async {
          insightsRequests++;
          final origin = request.url.queryParameters['dataOrigin']!;
          final farmId = int.parse(request.url.path.split('/')[3]);
          final payload = _overviewJson()
            ..['farmId'] = farmId
            ..['requestedDataOrigin'] = origin;
          return http.Response(jsonEncode(payload), 200);
        }),
      );
      final controller = SmartInsightsController(
        farmClient: farmClient,
        insightsClient: insightsClient,
        clock: () => DateTime(2026, 5, 30),
        farmPreference: () => 18,
      );
      addTearDown(controller.dispose);

      await controller.loadFarms();
      expect(controller.selectedFarm?.id, 18);
      expect(controller.response?.requestedDataOrigin, 'ALL');
      expect(insightsRequests, 1);

      await controller.setDataOrigin('SIMULATED');
      expect(controller.response?.requestedDataOrigin, 'SIMULATED');
      expect(insightsRequests, 2);
      await expectLater(
        controller.setPeriod(DateTime(2025, 1, 1), DateTime(2026, 1, 2)),
        throwsArgumentError,
      );
    },
  );

  testWidgets(
    'dashboard displays real response metrics and origin-separated trends',
    (tester) async {
      final farmClient = FarmApiClient(
        baseUrl: 'https://api.example.test',
        accessTokenProvider: () => 'test-token',
        client: MockClient(
          (_) async => http.Response(jsonEncode(_farmPage()), 200),
        ),
      );
      final insightsClient = SmartInsightsApiClient(
        baseUrl: 'https://api.example.test',
        accessTokenProvider: () => 'test-token',
        client: MockClient(
          (_) async => http.Response(jsonEncode(_overviewJson()), 200),
        ),
      );
      final controller = SmartInsightsController(
        farmClient: farmClient,
        insightsClient: insightsClient,
        clock: () => DateTime(2026, 5, 30),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SmartInsightsDashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Farm intelligence'), findsOneWidget);
      expect(find.text('Example Farm'), findsWidgets);
      expect(find.text('Animals'), findsOneWidget);
      expect(find.text('Overdue vaccinations'), findsOneWidget);
      expect(find.text('Physical'), findsWidgets);
      expect(find.text('Simulated'), findsWidgets);
      expect(find.textContaining('not probabilities'), findsWidgets);
      expect(
        find.byKey(const Key('smartInsights.chart.Activity trend')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('smartInsights.chart.anomalyScore')),
        findsOneWidget,
      );
    },
  );

  testWidgets('dashboard retries a farm-loading error', (tester) async {
    var failedOnce = false;
    final farmClient = FarmApiClient(
      baseUrl: 'https://api.example.test',
      accessTokenProvider: () => 'test-token',
      client: MockClient((_) async {
        if (!failedOnce) {
          failedOnce = true;
          return http.Response('{}', 503);
        }
        return http.Response(jsonEncode(_farmPage()), 200);
      }),
    );
    final insightsClient = SmartInsightsApiClient(
      baseUrl: 'https://api.example.test',
      accessTokenProvider: () => 'test-token',
      client: MockClient(
        (_) async => http.Response(jsonEncode(_overviewJson()), 200),
      ),
    );
    final controller = SmartInsightsController(
      farmClient: farmClient,
      insightsClient: insightsClient,
      clock: () => DateTime(2026, 5, 30),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SmartInsightsDashboardScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('temporarily unavailable'), findsOneWidget);

    await tester.tap(find.byKey(const Key('smartInsights.retry')));
    await tester.pumpAndSettle();
    expect(find.text('Farm intelligence'), findsOneWidget);
  });

  testWidgets('dashboard shows an empty state when the user has no farms', (
    tester,
  ) async {
    final farmClient = FarmApiClient(
      baseUrl: 'https://api.example.test',
      accessTokenProvider: () => 'test-token',
      client: MockClient(
        (_) async => http.Response(jsonEncode(_farmPage(ids: const [])), 200),
      ),
    );
    final insightsClient = SmartInsightsApiClient(
      baseUrl: 'https://api.example.test',
      accessTokenProvider: () => 'test-token',
      client: MockClient(
        (_) async => http.Response(jsonEncode(_overviewJson()), 200),
      ),
    );
    final controller = SmartInsightsController(
      farmClient: farmClient,
      insightsClient: insightsClient,
      clock: () => DateTime(2026, 5, 30),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SmartInsightsDashboardScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No farms available'), findsOneWidget);
    expect(find.byKey(const Key('smartInsights.loading')), findsNothing);
  });
}

Map<String, dynamic> _farmPage({List<int> ids = const [17]}) => {
  'content': ids
      .map(
        (id) => {
          'id': id,
          'name': id == 17 ? 'Example Farm' : 'Second Farm',
          'description': null,
          'addressLine': null,
          'locality': null,
          'region': null,
          'country': null,
          'createdAt': null,
          'updatedAt': null,
        },
      )
      .toList(),
  'page': 0,
  'size': 100,
  'totalElements': ids.length,
  'totalPages': 1,
  'first': true,
  'last': true,
};

Map<String, dynamic> _overviewJson() => {
  'farmId': 17,
  'farmName': 'Example Farm',
  'from': '2026-05-01',
  'to': '2026-05-30',
  'comparisonFrom': '2026-04-01',
  'comparisonTo': '2026-04-30',
  'requestedDataOrigin': 'ALL',
  'generatedAt': '2026-05-30T12:00:00Z',
  'totalAnimals': 12,
  'animalDistribution': [
    {'species': 'CATTLE', 'animalCount': 12},
  ],
  'collarCoverage': [
    {
      'dataOrigin': 'PHYSICAL',
      'totalCollars': 4,
      'activeCollars': 3,
      'assignedCollars': 3,
      'freshCollars': 2,
      'collarsWithoutReadings': 1,
      'lowOrCriticalBatteryCollars': 1,
      'averageLatestBatteryPercent': 72.5,
    },
    {
      'dataOrigin': 'SIMULATED',
      'totalCollars': 2,
      'activeCollars': 2,
      'assignedCollars': 2,
      'freshCollars': 2,
      'collarsWithoutReadings': 0,
      'lowOrCriticalBatteryCollars': 0,
      'averageLatestBatteryPercent': 94.0,
    },
  ],
  'telemetry': [
    {
      'dataOrigin': 'PHYSICAL',
      'readingCount': 42,
      'animalsWithReadings': 8,
      'animalsWithoutReadings': 4,
      'activityValueCount': 30,
      'averageActivityPercent': 61.2,
      'temperatureValueCount': 28,
      'averageTemperatureC': 38.1,
      'batteryValueCount': 35,
      'averageBatteryPercent': 72.5,
      'latestMeasuredAt': '2026-05-30T11:00:00Z',
      'latestReceivedAt': '2026-05-30T11:01:00Z',
    },
    {
      'dataOrigin': 'SIMULATED',
      'readingCount': 10,
      'animalsWithReadings': 2,
      'animalsWithoutReadings': 0,
      'activityValueCount': 10,
      'averageActivityPercent': 50.0,
      'temperatureValueCount': 0,
      'averageTemperatureC': null,
      'batteryValueCount': 10,
      'averageBatteryPercent': 94.0,
      'latestMeasuredAt': '2026-05-30T10:00:00Z',
      'latestReceivedAt': '2026-05-30T10:01:00Z',
    },
  ],
  'telemetryTrend': [
    {
      'date': '2026-05-02',
      'dataOrigin': 'PHYSICAL',
      'readingCount': 4,
      'animalsWithReadings': 3,
      'activityValueCount': 3,
      'averageActivityPercent': 60.0,
      'temperatureValueCount': 2,
      'averageTemperatureC': 38.0,
      'batteryValueCount': 3,
      'averageBatteryPercent': 73.0,
    },
    {
      'date': '2026-05-02',
      'dataOrigin': 'SIMULATED',
      'readingCount': 2,
      'animalsWithReadings': 1,
      'activityValueCount': 2,
      'averageActivityPercent': 50.0,
      'temperatureValueCount': 0,
      'averageTemperatureC': null,
      'batteryValueCount': 2,
      'averageBatteryPercent': 94.0,
    },
  ],
  'detections': [
    {
      'dataOrigin': 'PHYSICAL',
      'severity': 'HIGH',
      'category': 'ACTIVITY',
      'detectionCount': 2,
    },
  ],
  'alerts': [
    {
      'dataOrigin': 'PHYSICAL',
      'state': 'OPEN',
      'severity': 'HIGH',
      'alertCount': 1,
    },
  ],
  'mlAssessments': [
    {
      'dataOrigin': 'PHYSICAL',
      'status': 'COMPLETED',
      'assessmentCount': 4,
      'scoredAssessmentCount': 3,
      'averageAnomalyScore': 0.42,
    },
  ],
  'mlScoreTrend': [
    {
      'date': '2026-05-03',
      'dataOrigin': 'PHYSICAL',
      'scoredAssessmentCount': 1,
      'averageAnomalyScore': 0.42,
    },
  ],
  'smartCare': {
    'healthProfileCount': 8,
    'profileStatuses': [
      {'status': 'STABLE', 'animalCount': 6},
      {'status': 'MONITOR', 'animalCount': 2},
    ],
    'healthRecords': [
      {'recordType': 'VACCINATION', 'recordCount': 9},
    ],
    'vaccinationRecordCount': 9,
    'animalsWithVaccinationRecords': 7,
    'overdueVaccinationsAsOfPeriodEnd': 2,
    'vaccinationsDueWithin30DaysAfterPeriodEnd': 3,
    'treatmentRecordCount': 5,
    'activeTreatmentsAsOfPeriodEnd': 1,
    'veterinaryVisitCount': 2,
    'pendingReminders': 4,
    'overdueRemindersAsOfPeriodEnd': 2,
    'completedReminders': 7,
    'cancelledReminders': 1,
  },
  'smartResponse': [
    {
      'dataOrigin': 'PHYSICAL',
      'channel': 'PUSH',
      'status': 'SENT',
      'notificationCount': 3,
    },
  ],
  'smartResponseIncidents': [
    {
      'dataOrigin': 'PHYSICAL',
      'state': 'ACTIVE',
      'severity': 'HIGH',
      'incidentCount': 1,
    },
  ],
  'comparison': [
    {
      'dataOrigin': 'PHYSICAL',
      'currentTelemetryReadings': 42,
      'previousTelemetryReadings': 38,
      'currentDetections': 2,
      'previousDetections': 1,
      'currentAlerts': 1,
      'previousAlerts': 2,
      'currentMlAssessments': 4,
      'previousMlAssessments': 3,
    },
  ],
  'limitations': [
    'Physical and simulated telemetry are reported separately.',
    'ML anomaly scores are not probabilities or diagnoses.',
  ],
};
