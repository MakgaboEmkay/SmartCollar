import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_api_client.dart';
import 'package:smartcollar_frontend/features/herd_guardian/application/herd_guardian_controller.dart';
import 'package:smartcollar_frontend/features/herd_guardian/data/herd_guardian_api_client.dart';
import 'package:smartcollar_frontend/features/monitoring/application/monitoring_controller.dart';
import 'package:smartcollar_frontend/features/monitoring/data/monitoring_api_client.dart';
import 'package:smartcollar_frontend/features/monitoring/presentation/monitoring_dashboard_screen.dart';

void main() {
  test(
    'alert notification history survives a faster history response',
    () async {
      final harness = _Harness(delayAlertDetail: true);
      addTearDown(harness.close);
      await harness.controller.loadFarm(7);

      final detailRequest = harness.controller.loadAlertDetail(501);
      await Future<void>.delayed(Duration.zero);

      expect(
        harness
            .controller
            .alertNotificationHistory
            ?.content
            .single
            .notificationId,
        802,
      );
      expect(harness.controller.isLoadingNotificationHistory, isFalse);

      harness.completeDelayedAlertDetail();
      await detailRequest;
      expect(harness.controller.alertDetail?.alertId, 501);
      expect(
        harness
            .controller
            .alertNotificationHistory
            ?.content
            .single
            .notificationId,
        802,
      );
    },
  );

  testWidgets('renders backend baseline, detections and alert detail actions', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(find.text('Herd Guardian'), findsOneWidget);
    expect(find.text('Status: READY · Animal #72'), findsOneWidget);
    expect(find.textContaining('Latest physical measurement'), findsOneWidget);
    expect(find.textContaining('38.2'), findsWidgets);
    expect(find.textContaining('HIGH'), findsWidgets);
    expect(
      find.text(
        'Risk indicators support farmer review; they are not veterinary diagnoses.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('smartResponse.notifications')),
      findsOneWidget,
    );
    expect(find.textContaining('delivery not confirmed'), findsWidgets);

    await tester.ensureVisible(find.byKey(const Key('herdGuardian.alert.501')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('herdGuardian.alert.501')));
    await tester.pumpAndSettle();

    expect(find.text('Primary evidence'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Farmer response history'),
      300,
      scrollable: _alertDetailScrollable(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Farmer response history'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('smartResponse.history.802')),
      300,
      scrollable: _alertDetailScrollable(),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('provider delivery not confirmed'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('herdGuardian.alert.acknowledge')),
      300,
      scrollable: _alertDetailScrollable(),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('herdGuardian.alert.acknowledge')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('herdGuardian.alert.resolve')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('herdGuardian.action.note')),
      300,
      scrollable: _alertDetailScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('herdGuardian.action.note')),
      'Reviewed by farmer',
    );
    await tester.tap(find.byKey(const Key('herdGuardian.alert.acknowledge')));
    await tester.pumpAndSettle();
    expect(harness.actionNotes, ['Reviewed by farmer']);
    expect(harness.controller.alertDetail?.state, 'ACKNOWLEDGED');

    await tester.tap(find.byKey(const Key('herdGuardian.alert.resolve')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('herdGuardian.alert.confirmResolve')),
    );
    await tester.pumpAndSettle();
    expect(harness.controller.alertDetail?.state, 'RESOLVED');
  });

  testWidgets('explains model-not-ready state', (tester) async {
    await _expectAssessmentState(
      tester,
      'MODEL_NOT_READY',
      'A suitable trained model was not ready.',
    );
  });

  testWidgets('explains unavailable ML-service assessment state', (
    tester,
  ) async {
    await _expectAssessmentState(
      tester,
      'SERVICE_UNAVAILABLE',
      'The ML service could not respond.',
    );
  });

  testWidgets('explains invalid ML assessment response state', (tester) async {
    await _expectAssessmentState(
      tester,
      'INVALID_RESPONSE',
      'could not be verified',
    );
  });

  testWidgets('viewer sees read-only alert actions', (tester) async {
    final harness = _Harness(role: 'VIEWER', emptyDetections: true);
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(
      find.byKey(const Key('herdGuardian.empty.detections')),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byKey(const Key('herdGuardian.alert.501')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('herdGuardian.alert.501')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('herdGuardian.actions.readOnly')),
      300,
      scrollable: _alertDetailScrollable(),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('herdGuardian.actions.readOnly')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('herdGuardian.alert.acknowledge')),
      findsNothing,
    );
    expect(find.byKey(const Key('herdGuardian.alert.resolve')), findsNothing);
    expect(await harness.controller.acknowledgeAlert(), isFalse);
    expect(harness.actionNotes, isEmpty);
  });

  testWidgets(
    'renders completed physical ML evidence without probability claims',
    (tester) async {
      final harness = _Harness(mlAssessmentStatus: 'COMPLETED');
      addTearDown(harness.close);
      await _pumpDashboard(tester, harness);

      expect(
        find.textContaining('Machine-learning assessment · completed'),
        findsWidgets,
      );
      expect(
        find.textContaining('Anomaly score (not a probability): 0.42000'),
        findsWidgets,
      );
      expect(
        find.textContaining('Model version: if-v1-0123456789abcdef'),
        findsWidgets,
      );
      expect(find.textContaining('Training dataset: sha256:'), findsWidgets);
      expect(find.textContaining('physical collar telemetry'), findsWidgets);
      expect(find.textContaining('Feature comparisons'), findsWidgets);
      expect(find.textContaining('Activity · Observed: 50.0 %'), findsWidgets);
      expect(
        find.textContaining('Farm #7 · Animal #72 · Reading #44'),
        findsWidgets,
      );
      expect(
        find.textContaining('ML confidence is not calibrated'),
        findsWidgets,
      );
      expect(find.textContaining('LOW confidence'), findsNothing);
      expect(
        find.textContaining('not a disease or predator-attack probability'),
        findsWidgets,
      );
      expect(find.textContaining('% likelihood'), findsNothing);
    },
  );

  testWidgets('assessment history filters, paginates and opens details', (
    tester,
  ) async {
    final harness = _Harness(
      includeHistoryAssessment: true,
      multipleHistoryPages: true,
    );
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    final assessmentTile = find.byKey(
      const Key('herdGuardian.mlAssessmentHistory.109'),
    );
    await tester.ensureVisible(assessmentTile);
    await tester.pumpAndSettle();
    expect(assessmentTile, findsOneWidget);
    expect(find.textContaining('not a probability'), findsWidgets);

    await tester.tap(assessmentTile);
    await tester.pumpAndSettle();
    expect(find.text('ML assessment · Animal #72'), findsOneWidget);
    expect(find.textContaining('Training dataset: sha256:'), findsOneWidget);
    expect(find.textContaining('Historical collar #19'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final statusFilter = find.byKey(
      const Key('herdGuardian.mlAssessmentHistory.statusFilter'),
    );
    await tester.ensureVisible(statusFilter);
    await tester.pumpAndSettle();
    await tester.tap(statusFilter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('unavailable · service could not respond').last);
    await tester.pumpAndSettle();
    expect(
      harness.assessmentHistoryRequests.last.queryParameters['status'],
      'SERVICE_UNAVAILABLE',
    );

    final animalFilter = find.byKey(
      const Key('herdGuardian.mlAssessmentHistory.animalFilter'),
    );
    await tester.ensureVisible(animalFilter);
    await tester.pumpAndSettle();
    await tester.tap(animalFilter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fern · #72').last);
    await tester.pumpAndSettle();
    expect(
      harness.assessmentHistoryRequests.last.queryParameters['animalId'],
      '72',
    );

    final nextPage = find.byKey(
      const Key('herdGuardian.mlAssessmentHistory.next'),
    );
    await tester.ensureVisible(nextPage);
    await tester.pumpAndSettle();
    await tester.tap(nextPage);
    await tester.pumpAndSettle();
    expect(harness.assessmentHistoryRequests.last.queryParameters['page'], '1');
  });

  testWidgets('assessment history failure can be retried', (tester) async {
    final harness = _Harness(
      includeHistoryAssessment: true,
      historyFailuresRemaining: 1,
    );
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    final error = find.byKey(
      const Key('herdGuardian.error.mlAssessmentHistory'),
    );
    await tester.ensureVisible(error);
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('herdGuardian.mlAssessmentHistory.109')),
      findsOneWidget,
    );
  });

  testWidgets('labels simulated assessment data as demonstration only', (
    tester,
  ) async {
    final harness = _Harness(
      mlAssessmentStatus: 'COMPLETED',
      mlDataOrigin: 'SIMULATED',
    );
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(
      find.textContaining(
        'Simulated demonstration data — this is not a physical-animal result.',
      ),
      findsWidgets,
    );
    expect(find.textContaining('physical collar telemetry'), findsNothing);
  });

  testWidgets('shows explicit insufficient-history assessment state', (
    tester,
  ) async {
    final insufficient = _Harness(mlAssessmentStatus: 'INSUFFICIENT_HISTORY');
    addTearDown(insufficient.close);
    await _pumpDashboard(tester, insufficient);

    expect(
      find.textContaining('not ready · more history needed'),
      findsWidgets,
    );
    expect(find.textContaining('No anomaly score was produced'), findsWidgets);
    expect(find.textContaining('TEMPERATURE_DEVIATION'), findsWidgets);
  });

  testWidgets('shows explicit stale assessment state', (tester) async {
    final harness = _Harness(mlAssessmentStatus: 'MODEL_STALE');
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(
      harness.controller.detections?.content.single.mlAssessment?.status,
      'MODEL_STALE',
    );
    expect(find.textContaining('not used · model data is stale'), findsWidgets);
    expect(find.textContaining('too old to use for a finding'), findsWidgets);
  });

  testWidgets(
    'assessment retrieval failures can be retried without hiding rule detections',
    (tester) async {
      final harness = _Harness(
        mlAssessmentFailuresRemaining: 1,
        mlAssessmentStatusAfterRetry: 'COMPLETED',
      );
      addTearDown(harness.close);
      await _pumpDashboard(tester, harness);

      expect(find.textContaining('could not be loaded'), findsWidgets);
      expect(find.textContaining('TEMPERATURE_DEVIATION'), findsWidgets);
      await tester.drag(
        find.byKey(const Key('monitoring.dashboard')),
        const Offset(0, -1800),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Retry ML details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry ML details').first);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Machine-learning assessment · completed'),
        findsWidgets,
      );
      expect(find.textContaining('not a probability'), findsWidgets);
    },
  );

  testWidgets('shows explicit empty states when the backend returns no data', (
    tester,
  ) async {
    final harness = _Harness(emptyDetections: true, emptyAlerts: true);
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(
      find.byKey(const Key('herdGuardian.empty.detections')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('herdGuardian.empty.mlAssessmentHistory')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('herdGuardian.empty.alerts')), findsOneWidget);
  });

  testWidgets('shows retryable server failure for active alerts', (
    tester,
  ) async {
    final harness = _Harness(alertStatusCode: 503);
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(find.byKey(const Key('herdGuardian.error.alerts')), findsOneWidget);
    expect(find.text('Service unavailable'), findsOneWidget);
    expect(
      find.text(
        'SmartCollar is temporarily unavailable. Please try again later.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('marks only in-app notifications read and reflects API result', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    await tester.scrollUntilVisible(
      find.byKey(const Key('smartResponse.notification.markRead.801')),
      300,
      scrollable: _dashboardScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('smartResponse.notification.markRead.801')),
    );
    await tester.pumpAndSettle();

    expect(
      harness.controller.smartResponseNotifications!.content
          .singleWhere((item) => item.notificationId == 801)
          .readAt,
      isNotNull,
    );
    expect(
      find.byKey(const Key('smartResponse.notification.markRead.802')),
      findsNothing,
    );
  });
}

Future<void> _expectAssessmentState(
  WidgetTester tester,
  String status,
  String message,
) async {
  final harness = _Harness(mlAssessmentStatus: status);
  addTearDown(harness.close);
  await _pumpDashboard(tester, harness);

  expect(find.textContaining(status), findsWidgets);
  expect(find.textContaining(message), findsWidgets);
  expect(find.textContaining('TEMPERATURE_DEVIATION'), findsWidgets);
}

Future<void> _pumpDashboard(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [harness.routeObserver],
      home: MonitoringDashboardScreen(
        controller: harness.monitoringController,
        routeObserver: harness.routeObserver,
        herdGuardianController: harness.controller,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _alertDetailScrollable() => find
    .descendant(
      of: find.byKey(const Key('herdGuardian.alertDetail')),
      matching: find.byType(Scrollable),
    )
    .first;

Finder _dashboardScrollable() => find
    .descendant(
      of: find.byKey(const Key('monitoring.dashboard')),
      matching: find.byType(Scrollable),
    )
    .first;

class _Harness {
  _Harness({
    String role = 'OWNER',
    bool emptyDetections = false,
    bool emptyAlerts = false,
    int alertStatusCode = 200,
    bool delayAlertDetail = false,
    String? mlAssessmentStatus,
    String? mlAssessmentStatusAfterRetry,
    String mlDataOrigin = 'PHYSICAL',
    int mlAssessmentFailuresRemaining = 0,
    bool includeHistoryAssessment = false,
    bool multipleHistoryPages = false,
    int historyFailuresRemaining = 0,
  }) {
    final farmClient = MockClient((request) async {
      if (request.url.path == '/api/farms') {
        return http.Response(jsonEncode(_pageJson([_farmJson()])), 200);
      }
      if (request.url.path.endsWith('/members/1')) {
        return http.Response(jsonEncode(_memberJson(role)), 200);
      }
      return http.Response('{}', 404);
    });
    final monitoringClient = MockClient((request) async {
      if (request.url.path.endsWith('/collars')) {
        return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
      }
      if (request.url.path.endsWith('/animals')) {
        return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
      }
      if (request.url.path.endsWith('/telemetry/latest')) {
        return http.Response(jsonEncode(_readingJson()), 200);
      }
      return http.Response(jsonEncode(_pageJson([])), 200);
    });
    final guardianClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/ml-assessments/44')) {
        if (mlAssessmentFailuresRemaining > 0) {
          mlAssessmentFailuresRemaining--;
          return http.Response('{}', 503);
        }
        final responseStatus =
            mlAssessmentStatusAfterRetry ?? mlAssessmentStatus;
        if (responseStatus == null) {
          return http.Response('{}', 404);
        }
        return http.Response(
          jsonEncode(
            _mlAssessmentJson(status: responseStatus, dataOrigin: mlDataOrigin),
          ),
          200,
        );
      }
      if (path.endsWith('/ml-assessments')) {
        assessmentHistoryRequests.add(request.url);
        if (historyFailuresRemaining > 0) {
          historyFailuresRemaining--;
          return http.Response('{}', 503);
        }
        final page =
            int.tryParse(request.url.queryParameters['page'] ?? '') ?? 0;
        final status = request.url.queryParameters['status'] ?? 'COMPLETED';
        final historyContent = includeHistoryAssessment
            ? [_mlAssessmentJson(status: status)]
            : <Map<String, Object?>>[];
        return http.Response(
          jsonEncode(
            _historyPageJson(
              historyContent,
              page: page,
              totalElements: includeHistoryAssessment ? 2 : 0,
              totalPages: multipleHistoryPages ? 2 : 0,
            ),
          ),
          200,
        );
      }
      final detection = _detectionJson(
        mlAssessment: mlAssessmentStatus == null
            ? null
            : _mlAssessmentJson(
                status: mlAssessmentStatus,
                dataOrigin: mlDataOrigin,
              ),
      );
      if (path.endsWith('/baseline')) {
        return http.Response(jsonEncode(_baselineJson()), 200);
      }
      if (path.endsWith('/detections')) {
        return http.Response(
          jsonEncode(_pageJson(emptyDetections ? [] : [detection])),
          200,
        );
      }
      if (path.endsWith('/alerts') && !path.endsWith('/evidence')) {
        if (alertStatusCode != 200) {
          return http.Response('{}', alertStatusCode);
        }
        return http.Response(
          jsonEncode(_pageJson(emptyAlerts ? [] : [_alertJson()])),
          200,
        );
      }
      if (path.endsWith('/evidence')) {
        return http.Response(jsonEncode(_pageJson([detection])), 200);
      }
      if (path.endsWith('/smart-response/alerts/501/notifications')) {
        return http.Response(
          jsonEncode(_pageJson([_notificationJson(id: 802, channel: 'SMS')])),
          200,
        );
      }
      if (path.endsWith('/smart-response/notifications/801/read')) {
        return http.Response(
          jsonEncode(
            _notificationJson(
              id: 801,
              channel: 'IN_APP',
              readAt: '2026-12-01T10:05:00Z',
            ),
          ),
          200,
        );
      }
      if (path.endsWith('/smart-response/notifications')) {
        return http.Response(
          jsonEncode(
            _pageJson([
              _notificationJson(id: 801, channel: 'IN_APP'),
              _notificationJson(id: 802, channel: 'SMS'),
            ]),
          ),
          200,
        );
      }
      if (path.endsWith('/acknowledge')) {
        actionNotes.add(
          (jsonDecode(request.body) as Map<String, dynamic>)['note'] as String,
        );
        return http.Response(
          jsonEncode(_alertJson(state: 'ACKNOWLEDGED')),
          200,
        );
      }
      if (path.endsWith('/resolve')) {
        return http.Response(jsonEncode(_alertJson(state: 'RESOLVED')), 200);
      }
      if (path.endsWith('/alerts/501')) {
        if (delayAlertDetail) {
          return delayedAlertDetail.future;
        }
        return http.Response(jsonEncode(_alertJson(evidence: detection)), 200);
      }
      return http.Response('{}', 404);
    });

    farmApiClient = FarmApiClient(
      accessTokenProvider: _tokenProvider,
      baseUrl: 'http://api.test',
      client: farmClient,
    );
    monitoringApiClient = MonitoringApiClient(
      accessTokenProvider: _tokenProvider,
      baseUrl: 'http://api.test',
      client: monitoringClient,
    );
    guardianApiClient = HerdGuardianApiClient(
      accessTokenProvider: _tokenProvider,
      baseUrl: 'http://api.test',
      client: guardianClient,
    );
    monitoringController = MonitoringController(
      farmApiClient,
      monitoringApiClient,
      pollingInterval: const Duration(days: 1),
    );
    controller = HerdGuardianController(
      guardianApiClient,
      farmApiClient,
      () => 1,
    );
  }

  static String? _tokenProvider() => 'test-token';

  final List<String> actionNotes = [];
  final List<Uri> assessmentHistoryRequests = [];
  final Completer<http.Response> delayedAlertDetail = Completer();
  final RouteObserver<ModalRoute<dynamic>> routeObserver =
      RouteObserver<ModalRoute<dynamic>>();
  late final FarmApiClient farmApiClient;
  late final MonitoringApiClient monitoringApiClient;
  late final HerdGuardianApiClient guardianApiClient;
  late final MonitoringController monitoringController;
  late final HerdGuardianController controller;

  void completeDelayedAlertDetail() {
    delayedAlertDetail.complete(http.Response(jsonEncode(_alertJson()), 200));
  }

  void close() {
    monitoringController.dispose();
    controller.dispose();
    farmApiClient.close();
    monitoringApiClient.close();
    guardianApiClient.close();
  }
}

Map<String, Object?> _farmJson() => {
  'id': 7,
  'name': 'North Farm',
  'description': null,
  'addressLine': null,
  'locality': null,
  'region': null,
  'country': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, Object?> _memberJson(String role) => {
  'farmId': 7,
  'userId': 1,
  'fullName': 'Farmer',
  'role': role,
  'createdAt': '2026-01-01T00:00:00Z',
};

Map<String, Object?> _collarJson() => {
  'id': 19,
  'farmId': 7,
  'animalId': 72,
  'collarType': 'PHYSICAL',
  'deviceIdentifier': 'collar-19',
  'name': 'Field collar',
  'active': true,
  'lastSeenAt': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, Object?> _animalJson() => {
  'id': 72,
  'farmId': 7,
  'name': 'Fern',
  'tagIdentifier': 'C-72',
  'species': 'Cattle',
  'breed': 'Nguni',
  'sex': 'FEMALE',
  'dateOfBirth': null,
  'notes': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, Object?> _readingJson() => {
  'eventUuid': 'event-latest',
  'measuredAt': '2026-12-01T10:00:00Z',
  'receivedAt': '2026-12-01T10:00:01Z',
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
  'dataOrigin': 'PHYSICAL',
  'schemaVersion': 1,
};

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
      'sampleCount': 20,
      'occurrenceCount': 0,
      'status': 'READY',
      'confidence': 'MODERATE',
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

Map<String, Object?> _detectionJson({Map<String, Object?>? mlAssessment}) => {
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
  'source': mlAssessment == null ? 'RULE_BASED' : 'MACHINE_LEARNING',
  'mlAssessment': mlAssessment,
};

Map<String, Object?> _mlAssessmentJson({
  required String status,
  String dataOrigin = 'PHYSICAL',
}) => {
  'assessmentId': 109,
  'readingId': 44,
  'eventUuid': 'event-44',
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'assignmentId': 24,
  'status': status,
  'failureCode': status == 'COMPLETED' ? null : status,
  'modelVersion': status == 'COMPLETED' || status == 'MODEL_STALE'
      ? 'if-v1-0123456789abcdef'
      : null,
  'anomalyScore': status == 'COMPLETED' ? 0.42 : null,
  'riskCategory': status == 'COMPLETED' ? 'ANOMALOUS_PATTERN' : null,
  'featureDeviations': status == 'COMPLETED'
      ? [
          {
            'feature': 'activityPercent',
            'unit': '%',
            'observedValue': 50.0,
            'trainingMedian': 35.0,
            'differenceFromMedian': 15.0,
            'robustZScore': 1.2,
            'missing': false,
            'trainingMissingRate': 0.0,
            'trainingFrequency': null,
            'unseenCategory': false,
          },
        ]
      : [],
  'explanation': status == 'COMPLETED'
      ? 'Unusual activity pattern, not a diagnosis.'
      : 'The ML assessment was unavailable for this reading.',
  'dataOrigin': dataOrigin,
  'trainingDataOrigin': status == 'COMPLETED' ? dataOrigin : null,
  'trainingDatasetVersion': status == 'COMPLETED'
      ? 'sha256:${List.filled(64, 'c').join()}'
      : null,
  'trainingSampleCount': status == 'COMPLETED' ? 100 : null,
  'calibratedProbability': status == 'COMPLETED' ? false : null,
  'modelTrainedAt': status == 'COMPLETED' || status == 'MODEL_STALE'
      ? '2026-11-30T10:00:00.000Z'
      : null,
  'trainingPeriodStart': status == 'COMPLETED' || status == 'MODEL_STALE'
      ? '2026-11-01T10:00:00.000Z'
      : null,
  'trainingPeriodEnd': status == 'COMPLETED' || status == 'MODEL_STALE'
      ? '2026-11-29T10:00:00.000Z'
      : null,
  'measuredAt': '2026-12-01T10:00:00.000Z',
  'receivedAt': '2026-12-01T10:00:01.000Z',
  'assessedAt': '2026-12-01T10:00:02.000Z',
};

Map<String, Object?> _alertJson({
  String state = 'ACTIVE',
  Map<String, Object?>? evidence,
}) => {
  'alertId': 501,
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'state': state,
  'createdAt': '2026-12-01T10:00:02Z',
  'acknowledgedAt': state == 'ACKNOWLEDGED' ? '2026-12-01T10:05:00Z' : null,
  'resolvedAt': state == 'RESOLVED' ? '2026-12-01T11:00:00Z' : null,
  'evidence': evidence ?? _detectionJson(),
  'supportingDetectionCount': 2,
  'responses': [],
};

Map<String, Object?> _notificationJson({
  required int id,
  required String channel,
  String? readAt,
}) => {
  'notificationId': id,
  'farmId': 7,
  'alertId': 501,
  'channel': channel,
  'status': channel == 'IN_APP' ? 'AVAILABLE' : 'QUEUED',
  'escalationStep': channel == 'IN_APP' ? 0 : 1,
  'scheduledAt': '2026-12-01T10:00:02Z',
  'nextAttemptAt': '2026-12-01T10:00:02Z',
  'createdAt': '2026-12-01T10:00:02Z',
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

Map<String, Object?> _historyPageJson(
  List<Map<String, Object?>> content, {
  required int page,
  required int totalElements,
  required int totalPages,
}) => {
  'content': content,
  'page': page,
  'size': 20,
  'totalElements': totalElements,
  'totalPages': totalPages,
  'first': page == 0,
  'last': totalPages == 0 || page >= totalPages - 1,
};
