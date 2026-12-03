import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/app/smartcollar_app.dart';
import 'package:smartcollar_frontend/core/theme/app_theme.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_api_client.dart';
import 'package:smartcollar_frontend/features/herd_guardian/data/herd_guardian_api_client.dart';
import 'package:smartcollar_frontend/features/monitoring/data/monitoring_api_client.dart';
import 'package:smartcollar_frontend/features/smartcare/application/smartcare_controller.dart';
import 'package:smartcollar_frontend/features/smartcare/data/smartcare_api_client.dart';
import 'package:smartcollar_frontend/features/smartcare/presentation/smartcare_dashboard_screen.dart';

void main() {
  testWidgets('authenticated home and monitoring animal both open SmartCare', (
    tester,
  ) async {
    final smartCarePaths = <String>[];
    final app = SmartCollarApp(
      authApiClient: AuthApiClient(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          if (request.url.path == '/api/auth/login') {
            return http.Response(
              jsonEncode({
                'challengeId': 'challenge',
                'expiresInSeconds': 300,
                'resendAfterSeconds': 60,
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'accessToken': 'session-token',
              'tokenType': 'Bearer',
              'expiresIn': 900,
              'user': {
                'id': 42,
                'email': 'farmer@example.test',
                'fullName': 'Example Farmer',
                'phoneNumber': null,
              },
            }),
            200,
          );
        }),
      ),
      farmHttpClient: MockClient((request) async {
        if (request.url.path == '/api/farms') {
          return http.Response(jsonEncode(_page([_farmJson()])), 200);
        }
        return http.Response(jsonEncode(_memberJson('OWNER')), 200);
      }),
      monitoringHttpClient: MockClient((request) async {
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_page([_animalJson()])), 200);
        }
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_page([])), 200);
        }
        if (request.url.path.contains('/herd-guardian/') &&
            (request.url.path.endsWith('/detections') ||
                request.url.path.endsWith('/alerts') ||
                request.url.path.endsWith('/incidents') ||
                request.url.path.endsWith('/notifications'))) {
          return http.Response(jsonEncode(_page([])), 200);
        }
        return http.Response('{}', 200);
      }),
      smartCareHttpClient: MockClient((request) async {
        smartCarePaths.add(request.url.path);
        if (request.url.path.endsWith('/profile')) {
          return http.Response(jsonEncode(_profileJson()), 200);
        }
        if (request.url.path.endsWith('/records')) {
          return http.Response(jsonEncode(_page([_recordJson()])), 200);
        }
        return http.Response(jsonEncode(_page([])), 200);
      }),
    );

    await tester.pumpWidget(app);
    await tester.ensureVisible(find.text('Sign in').first);
    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login.email')),
      'farmer@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('login.password')),
      'long-enough-password',
    );
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otp.code')), '123456');
    await tester.tap(find.byKey(const Key('otp.verify')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dashboard.openSmartCare')));
    await tester.pumpAndSettle();
    expect(find.text('SmartCare'), findsOneWidget);
    expect(find.text('Animals with profiles'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dashboard.monitorLivestock')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('monitoring.animal.smartCare.72')),
      250,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('monitoring.dashboard')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('monitoring.animal.smartCare.72')));
    await tester.pumpAndSettle();
    expect(find.text('Fern · SmartCare'), findsOneWidget);
    expect(smartCarePaths, isNotEmpty);
    expect(
      smartCarePaths.every(
        (path) => path.startsWith('/api/farms/7/animals/72/health/'),
      ),
      isTrue,
    );
  });

  testWidgets('dashboard opens animal history and shows backend records', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(find.text('Animals with profiles'), findsOneWidget);
    expect(find.text('1 of 1'), findsOneWidget);
    expect(find.text('Upcoming vaccinations'), findsOneWidget);
    expect(
      harness.controller.animals.single.recentRecords.single.title,
      'Daily health note',
    );

    await tester.scrollUntilVisible(
      find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(
      find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fern · SmartCare'), findsOneWidget);
    expect(find.text('Health profile'), findsOneWidget);
    expect(find.text('Recorded status'), findsOneWidget);
    expect(find.text('Recorded as stable'), findsOneWidget);
    expect(find.text('No health profile recorded'), findsNothing);
    await _scrollTo(tester, find.byKey(const Key('smartCare.vaccination.21')));
    expect(find.text('Routine vaccination'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const Key('smartCare.treatment.25')));
    expect(find.text('Recorded concern'), findsOneWidget);
  });

  testWidgets('required health record fields block an empty submission', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _openAnimal(tester, harness);

    await _scrollTo(tester, find.byKey(const Key('smartCare.records.add')));
    await tester.tap(find.byKey(const Key('smartCare.records.add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('smartCare.record.save')));
    await tester.pumpAndSettle();

    expect(find.text('Record title is required.'), findsOneWidget);
    expect(harness.records, hasLength(1));
  });

  testWidgets(
    'viewer can read health history but does not see write controls',
    (tester) async {
      final harness = _Harness(role: 'VIEWER');
      addTearDown(harness.close);
      await _pumpDashboard(tester, harness);
      await tester.scrollUntilVisible(
        find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(
        find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Read-only access'), findsOneWidget);
      await _scrollTo(tester, find.text('Health profile'));
      expect(find.byKey(const Key('smartCare.profile.edit')), findsNothing);
      await _scrollTo(tester, find.text('Vaccinations'));
      expect(find.byKey(const Key('smartCare.vaccinations.add')), findsNothing);
      await _scrollTo(tester, find.text('Treatments and medications'));
      expect(find.byKey(const Key('smartCare.treatments.add')), findsNothing);
      await _scrollTo(tester, find.text('Health reminders'));
      expect(find.byKey(const Key('smartCare.reminders.add')), findsNothing);
    },
  );

  testWidgets('profile edits and vaccination records use authenticated APIs', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _openAnimal(tester, harness);

    await _scrollTo(tester, find.byKey(const Key('smartCare.profile.edit')));
    await tester.tap(find.byKey(const Key('smartCare.profile.edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('smartCare.profile.status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Under care').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('smartCare.profile.save')));
    await tester.pumpAndSettle();

    expect(harness.profile['healthStatus'], 'UNDER_CARE');
    await _scrollTo(tester, find.byKey(const Key('smartCare.profile.edit')));
    expect(find.text('Under care'), findsOneWidget);

    await _scrollTo(
      tester,
      find.byKey(const Key('smartCare.vaccinations.add')),
    );
    await tester.tap(find.byKey(const Key('smartCare.vaccinations.add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('smartCare.field.vaccination.name')),
      'Routine booster',
    );
    await tester.tap(find.byKey(const Key('smartCare.vaccination.save')));
    await tester.pumpAndSettle();

    expect(
      harness.vaccinations.any(
        (item) => item['vaccinationName'] == 'Routine booster',
      ),
      isTrue,
    );
    expect(find.text('Routine booster'), findsOneWidget);
  });

  testWidgets('treatment form keeps dosage blank unless the user supplies it', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _openAnimal(tester, harness);

    await _scrollTo(tester, find.byKey(const Key('smartCare.treatments.add')));
    await tester.tap(find.byKey(const Key('smartCare.treatments.add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('smartCare.field.reason.for.treatment')),
      'Observed concern',
    );
    await tester.enterText(
      find.byKey(const Key('smartCare.field.treatment.description')),
      'Recorded by farm staff',
    );
    await tester.tap(find.byKey(const Key('smartCare.treatment.save')));
    await tester.pumpAndSettle();

    final created = harness.treatments.last;
    expect(created['treatmentReason'], 'Observed concern');
    expect(created['medicationName'], isNull);
    expect(created['dosage'], isNull);
    expect(find.textContaining('No end date recorded'), findsWidgets);
  });

  testWidgets('treatment edits retain and display revision history', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _openAnimal(tester, harness);

    await _scrollTo(
      tester,
      find.byKey(const Key('smartCare.treatment.edit.25')),
    );
    await tester.tap(find.byKey(const Key('smartCare.treatment.edit.25')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('smartCare.field.treatment.description')),
      'Updated treatment details',
    );
    await tester.tap(find.byKey(const Key('smartCare.treatment.save')));
    await tester.pumpAndSettle();

    expect(
      harness.treatments.single['treatmentDescription'],
      'Updated treatment details',
    );
    await _scrollTo(
      tester,
      find.byKey(const Key('smartCare.treatment.revisions.25')),
    );
    await tester.tap(find.byKey(const Key('smartCare.treatment.revisions.25')));
    await tester.pumpAndSettle();

    expect(find.text('Revision 1'), findsOneWidget);
    expect(find.textContaining('Previous description'), findsOneWidget);
  });

  testWidgets('veterinary visits can be recorded with supplied notes', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _openAnimal(tester, harness);

    await _scrollTo(tester, find.byKey(const Key('smartCare.vetVisits.add')));
    await tester.tap(find.byKey(const Key('smartCare.vetVisits.add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('smartCare.field.reason.for.visit')),
      'Routine examination',
    );
    await tester.enterText(
      find.byKey(const Key('smartCare.field.veterinarian')),
      'Dr Example',
    );
    await tester.tap(find.byKey(const Key('smartCare.vetVisit.save')));
    await tester.pumpAndSettle();

    expect(
      harness.veterinaryVisits.single['visitReason'],
      'Routine examination',
    );
    expect(harness.veterinaryVisits.single['veterinarianName'], 'Dr Example');
    expect(find.text('Routine examination'), findsOneWidget);
  });

  testWidgets('overdue reminder can be completed after confirmation', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.close);
    await _openAnimal(tester, harness);

    await _scrollTo(
      tester,
      find.byKey(const Key('smartCare.reminder.complete.41')),
    );
    await tester.tap(find.byKey(const Key('smartCare.reminder.complete.41')));
    await tester.pumpAndSettle();
    expect(find.text('Confirm reminder mark as completed'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('smartCare.reminder.confirmComplete')),
    );
    await tester.pumpAndSettle();

    expect(harness.reminders.single['status'], 'COMPLETED');
    expect(find.text('Completed'), findsOneWidget);
    expect(
      find.byKey(const Key('smartCare.reminder.complete.41')),
      findsNothing,
    );
  });

  testWidgets(
    'links and opens Herd Guardian detections without resolving alerts',
    (tester) async {
      final harness = _Harness();
      addTearDown(harness.close);
      await _openAnimal(tester, harness);

      await _scrollTo(tester, find.byKey(const Key('smartCare.record.11')));
      await tester.tap(find.byKey(const Key('smartCare.record.11')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('smartCare.evidence.addLink')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detections'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('smartCare.evidence.options.selector')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Detection #33').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('smartCare.evidence.options.link')),
      );
      await tester.pumpAndSettle();

      expect(harness.links.single['detectionId'], 33);
      expect(find.text('Detection #33'), findsOneWidget);
      await tester.tap(find.byKey(const Key('smartCare.evidence.link.9')));
      await tester.pumpAndSettle();

      expect(find.text('Herd Guardian detection'), findsOneWidget);
      expect(find.textContaining('not a veterinary diagnosis'), findsOneWidget);
      expect(harness.alertState, 'ACTIVE');
    },
  );

  testWidgets('dashboard retries a failed backend request', (tester) async {
    final harness = _Harness(failFirstVaccinationRequest: true);
    addTearDown(harness.close);
    await _pumpDashboard(tester, harness);

    expect(find.byKey(const Key('smartCare.dashboard.error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('smartCare.dashboard.retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('smartCare.dashboard.error')), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
      findsOneWidget,
    );
  });
}

Future<void> _pumpDashboard(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SmartCareDashboardScreen(controller: harness.controller),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openAnimal(WidgetTester tester, _Harness harness) async {
  await _pumpDashboard(tester, harness);
  await tester.scrollUntilVisible(
    find.byKey(const Key('smartCare.dashboard.openAnimal.72')),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.byKey(const Key('smartCare.dashboard.openAnimal.72')));
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('smartCare.animal.scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

class _Harness {
  _Harness({String role = 'STAFF', bool failFirstVaccinationRequest = false}) {
    farmClient = FarmApiClient(
      accessTokenProvider: () => 'token',
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        if (request.url.path == '/api/farms') {
          return http.Response(jsonEncode(_page([_farmJson()])), 200);
        }
        if (request.url.path == '/api/farms/7/members/42') {
          return http.Response(jsonEncode(_memberJson(role)), 200);
        }
        return http.Response('{}', 404);
      }),
    );
    monitoringClient = MonitoringApiClient(
      accessTokenProvider: () => 'token',
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        return http.Response(jsonEncode(_page([_animalJson()])), 200);
      }),
    );
    smartCareClient = SmartCareApiClient(
      accessTokenProvider: () => 'token',
      baseUrl: 'http://api.test',
      client: MockClient(_smartCareResponse),
    );
    herdGuardianClient = HerdGuardianApiClient(
      accessTokenProvider: () => 'token',
      baseUrl: 'http://api.test',
      client: MockClient(_herdGuardianResponse),
    );
    controller = SmartCareDashboardController(
      farmApiClient: farmClient,
      monitoringApiClient: monitoringClient,
      smartCareApiClient: smartCareClient,
      herdGuardianApiClient: herdGuardianClient,
      currentUserId: () => 42,
    );
    _failFirstVaccinationRequest = failFirstVaccinationRequest;
  }

  late final FarmApiClient farmClient;
  late final MonitoringApiClient monitoringClient;
  late final SmartCareApiClient smartCareClient;
  late final HerdGuardianApiClient herdGuardianClient;
  late final SmartCareDashboardController controller;
  bool _failFirstVaccinationRequest = false;
  bool _failedVaccinationRequest = false;
  Map<String, Object?> profile = _profileJson();
  final List<Map<String, Object?>> records = [_recordJson()];
  final List<Map<String, Object?>> vaccinations = [_vaccinationJson()];
  final List<Map<String, Object?>> treatments = [_treatmentJson()];
  final List<Map<String, Object?>> treatmentRevisions = [
    _treatmentRevisionJson(),
  ];
  final List<Map<String, Object?>> veterinaryVisits = [];
  final List<Map<String, Object?>> reminders = [_reminderJson()];
  final List<Map<String, Object?>> links = [];
  String alertState = 'ACTIVE';

  Future<http.Response> _smartCareResponse(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/profile') && request.method == 'GET') {
      return http.Response(jsonEncode(profile), 200);
    }
    if (path.endsWith('/profile') && request.method == 'PUT') {
      profile = {
        ...profile,
        ...jsonDecode(request.body) as Map<String, Object?>,
      };
      return http.Response(jsonEncode(profile), 200);
    }
    if (path.contains('/herd-guardian-links') && request.method == 'GET') {
      return http.Response(jsonEncode(links), 200);
    }
    if (path.contains('/herd-guardian-links') && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final link = _linkJson(
        linkId: links.length + 9,
        alertId: body['alertId'] as int?,
        detectionId: body['detectionId'] as int?,
      );
      links.add(link);
      return http.Response(jsonEncode(link), 201);
    }
    if (path.endsWith('/records') && request.method == 'GET') {
      return http.Response(jsonEncode(_page(records)), 200);
    }
    if (path.endsWith('/records') && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final record = _recordJson(
        id: records.length + 11,
        title: body['title'] as String,
        summary: body['summary'] as String?,
      );
      records.add(record);
      return http.Response(jsonEncode(record), 201);
    }
    if (path.endsWith('/vaccinations') && request.method == 'GET') {
      if (_failFirstVaccinationRequest && !_failedVaccinationRequest) {
        _failedVaccinationRequest = true;
        return http.Response('{}', 503);
      }
      return http.Response(jsonEncode(_page(vaccinations)), 200);
    }
    if (path.endsWith('/vaccinations') && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final vaccination = _vaccinationJson(
        id: vaccinations.length + 21,
        name: body['vaccinationName'] as String,
        dueStatus: body['nextDueOn'] == null ? 'NOT_SCHEDULED' : 'UPCOMING',
        dueOn: body['nextDueOn'] as String?,
      );
      vaccinations.add(vaccination);
      return http.Response(jsonEncode(vaccination), 201);
    }
    if (path.endsWith('/treatments') && request.method == 'GET') {
      return http.Response(jsonEncode(_page(treatments)), 200);
    }
    if (path.endsWith('/treatments') && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final treatment = _treatmentJson(
        id: treatments.length + 25,
        reason: body['treatmentReason'] as String,
        description: body['treatmentDescription'] as String,
        medication: body['medicationName'] as String?,
        dosage: body['dosage'] as String?,
      );
      treatments.add(treatment);
      return http.Response(jsonEncode(treatment), 201);
    }
    if (path.contains('/treatments/') && path.endsWith('/revisions')) {
      return http.Response(jsonEncode(_page(treatmentRevisions)), 200);
    }
    if (path.contains('/treatments/') && request.method == 'PUT') {
      final recordId = int.parse(
        path.split('/').lastWhere((segment) => int.tryParse(segment) != null),
      );
      final index = treatments.indexWhere(
        (item) => item['recordId'] == recordId,
      );
      final body = jsonDecode(request.body) as Map<String, Object?>;
      final updated = {
        ...treatments[index],
        ...body,
        'updatedBy': 42,
        'updatedAt': '2026-03-10T08:00:00Z',
      };
      treatments[index] = updated;
      return http.Response(jsonEncode(updated), 200);
    }
    if (path.endsWith('/veterinary-visits') && request.method == 'GET') {
      return http.Response(jsonEncode(_page(veterinaryVisits)), 200);
    }
    if (path.endsWith('/veterinary-visits') && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final visit = _veterinaryVisitJson(
        id: veterinaryVisits.length + 51,
        reason: body['visitReason'] as String,
        veterinarian: body['veterinarianName'] as String?,
      );
      veterinaryVisits.add(visit);
      return http.Response(jsonEncode(visit), 201);
    }
    if (path.endsWith('/reminders') && request.method == 'GET') {
      var filtered = [...reminders];
      final type = request.url.queryParameters['reminderType'];
      final status = request.url.queryParameters['status'];
      if (type != null) {
        filtered = filtered
            .where((item) => item['reminderType'] == type)
            .toList();
      }
      if (status != null) {
        filtered = filtered.where((item) => item['status'] == status).toList();
      }
      return http.Response(jsonEncode(_page(filtered)), 200);
    }
    if (path.endsWith('/reminders') && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final reminder = _reminderJson(
        id: reminders.length + 41,
        title: body['title'] as String,
        type: body['reminderType'] as String,
        status: 'PENDING',
        dueAt: body['dueAt'] as String,
      );
      reminders.add(reminder);
      return http.Response(jsonEncode(reminder), 201);
    }
    if (path.contains('/reminders/') && path.endsWith('/complete')) {
      final id = int.parse(
        path.split('/').lastWhere((segment) => int.tryParse(segment) != null),
      );
      final reminder = reminders.firstWhere((item) => item['reminderId'] == id);
      reminder['status'] = 'COMPLETED';
      reminder['completedAt'] = '2026-03-10T08:00:00Z';
      return http.Response(jsonEncode(reminder), 200);
    }
    if (path.contains('/reminders/') && path.endsWith('/cancel')) {
      final reminder = reminders.first;
      reminder['status'] = 'CANCELLED';
      return http.Response(jsonEncode(reminder), 200);
    }
    if (path.contains('/reminders/') && request.method == 'PUT') {
      final reminder = reminders.first;
      return http.Response(jsonEncode(reminder), 200);
    }
    return http.Response('{}', 404);
  }

  Future<http.Response> _herdGuardianResponse(http.Request request) async {
    if (request.url.path.endsWith('/herd-guardian/incidents') ||
        request.url.path.endsWith('/herd-guardian/detections')) {
      final content = request.url.path.endsWith('/incidents')
          ? [_alertJson()]
          : [_detectionJson()];
      return http.Response(jsonEncode(_page(content)), 200);
    }
    if (request.url.path.endsWith('/herd-guardian/alerts/55')) {
      return http.Response(jsonEncode(_alertJson()), 200);
    }
    return http.Response('{}', 404);
  }

  void close() {
    controller.dispose();
    farmClient.close();
    monitoringClient.close();
    smartCareClient.close();
    herdGuardianClient.close();
  }
}

Map<String, Object?> _page(List<Map<String, Object?>> content) => {
  'content': content,
  'page': 0,
  'size': 100,
  'totalElements': content.length,
  'totalPages': content.isEmpty ? 0 : 1,
  'first': true,
  'last': true,
};

Map<String, Object?> _farmJson() => {
  'id': 7,
  'name': 'North Farm',
  'description': null,
  'addressLine': null,
  'locality': null,
  'region': null,
  'country': null,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _memberJson(String role) => {
  'farmId': 7,
  'userId': 42,
  'fullName': 'Farmer',
  'role': role,
  'createdAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _animalJson() => {
  'id': 72,
  'farmId': 7,
  'name': 'Fern',
  'tagIdentifier': 'T-72',
  'species': 'Cattle',
  'breed': 'Nguni',
  'sex': 'FEMALE',
  'dateOfBirth': '2022-01-01',
  'notes': null,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _profileJson({String healthStatus = 'STABLE'}) => {
  'profileId': 4,
  'farmId': 7,
  'animalId': 72,
  'healthStatus': healthStatus,
  'healthNotes': null,
  'knownAllergies': null,
  'healthConsiderations': null,
  'lastReviewedAt': null,
  'nextReviewAt': null,
  'updatedBy': 42,
  'createdAt': '2026-01-01T10:00:00Z',
  'updatedAt': '2026-01-01T10:00:00Z',
};

Map<String, Object?> _recordJson({
  int id = 11,
  String title = 'Daily health note',
  String? summary = 'Recorded by farm staff',
}) => {
  'recordId': id,
  'farmId': 7,
  'animalId': 72,
  'recordType': 'NOTE',
  'title': title,
  'summary': summary,
  'occurredAt': '2026-03-01T10:00:00Z',
  'createdBy': 42,
  'createdAt': '2026-03-01T10:00:00Z',
};

Map<String, Object?> _vaccinationJson({
  int id = 21,
  String name = 'Routine vaccination',
  String dueStatus = 'UPCOMING',
  String? dueOn = '2026-04-04',
}) => {
  'recordId': id,
  'farmId': 7,
  'animalId': 72,
  'vaccinationName': name,
  'vaccinationType': null,
  'administeredOn': '2026-02-01',
  'nextDueOn': dueOn,
  'administrationStatus': 'COMPLETED',
  'nextDueStatus': dueStatus,
  'productDetails': null,
  'administeredBy': 'Farm staff',
  'notes': null,
  'supportingReference': null,
};

Map<String, Object?> _treatmentJson({
  int id = 25,
  String reason = 'Recorded concern',
  String description = 'Treatment details provided by the farmer',
  String? medication,
  String? dosage,
}) => {
  'recordId': id,
  'farmId': 7,
  'animalId': 72,
  'treatmentReason': reason,
  'treatmentDescription': description,
  'medicationName': medication,
  'dosage': dosage,
  'administrationRoute': null,
  'frequency': null,
  'startedOn': '2026-01-01',
  'endedOn': null,
  'outcome': null,
  'notes': null,
  'administeredBy': null,
  'updatedBy': 42,
  'updatedAt': null,
};

Map<String, Object?> _treatmentRevisionJson() => {
  'revisionId': 1,
  'treatmentRecordId': 25,
  'revisionNumber': 1,
  'previousValuesJson': '{"treatmentDescription":"Previous description"}',
  'changedBy': 42,
  'changedAt': '2026-03-10T08:00:00Z',
};

Map<String, Object?> _veterinaryVisitJson({
  int id = 51,
  required String reason,
  String? veterinarian,
}) => {
  'recordId': id,
  'farmId': 7,
  'animalId': 72,
  'veterinarianName': veterinarian,
  'practiceName': null,
  'visitReason': reason,
  'clinicalNotes': null,
  'findings': null,
  'recommendations': null,
  'visitedOn': '2026-03-04',
  'followUpOn': null,
  'relatedRecordIds': <int>[],
};

Map<String, Object?> _reminderJson({
  int id = 41,
  String title = 'Health review reminder',
  String type = 'HEALTH_REVIEW',
  String status = 'OVERDUE',
  String dueAt = '2026-03-10T07:00:00Z',
}) => {
  'reminderId': id,
  'farmId': 7,
  'animalId': 72,
  'relatedRecordId': null,
  'reminderType': type,
  'title': title,
  'details': null,
  'dueAt': dueAt,
  'status': status,
  'completedAt': null,
  'createdBy': 42,
  'updatedBy': 42,
  'createdAt': '2026-03-01T10:00:00Z',
  'updatedAt': '2026-03-01T10:00:00Z',
};

Map<String, Object?> _detectionJson() => {
  'detectionId': 33,
  'readingId': 44,
  'eventUuid': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'category': 'TEMPERATURE',
  'observedValue': '39.1',
  'unit': '°C',
  'expectedMedian': 38.2,
  'expectedLowerBound': 37.5,
  'expectedUpperBound': 38.9,
  'deviationMagnitude': 0.9,
  'severity': 'HIGH',
  'confidence': 'MEDIUM',
  'supportingSampleCount': 12,
  'measuredAt': '2026-03-04T10:00:00Z',
  'detectedAt': '2026-03-04T10:05:00Z',
  'historical': false,
  'explanation': 'Observed temperature differs from the recorded range.',
  'source': 'STATISTICAL',
  'mlAssessment': null,
};

Map<String, Object?> _alertJson() => {
  'alertId': 55,
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'state': 'ACTIVE',
  'createdAt': '2026-03-04T10:05:00Z',
  'acknowledgedAt': null,
  'resolvedAt': null,
  'evidence': _detectionJson(),
  'supportingDetectionCount': 1,
  'responses': <Object>[],
};

Map<String, Object?> _linkJson({
  int linkId = 9,
  int? alertId,
  int? detectionId,
}) => {
  'linkId': linkId,
  'healthRecordId': 11,
  'farmId': 7,
  'animalId': 72,
  'alertId': alertId,
  'detectionId': detectionId,
  'linkedBy': 42,
  'linkedAt': '2026-03-04T11:00:00Z',
};
