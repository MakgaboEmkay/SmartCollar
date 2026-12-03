import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/app/smartcollar_app.dart';
import 'package:smartcollar_frontend/core/theme/app_theme.dart';
import 'package:smartcollar_frontend/features/auth/data/auth_api_client.dart';
import 'package:smartcollar_frontend/features/farms/data/farm_api_client.dart';
import 'package:smartcollar_frontend/features/monitoring/application/monitoring_controller.dart';
import 'package:smartcollar_frontend/features/monitoring/data/monitoring_api_client.dart';
import 'package:smartcollar_frontend/features/monitoring/presentation/monitoring_dashboard_screen.dart';

void main() {
  testWidgets(
    'authenticated home opens monitoring without replacing farm management',
    (tester) async {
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
                'accessToken': 'synthetic-access-token',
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
        farmHttpClient: MockClient(
          (_) async => http.Response(jsonEncode(_farmPage([_farmJson()])), 200),
        ),
        monitoringHttpClient: MockClient((request) async {
          if (request.url.path.endsWith('/collars')) {
            return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
          }
          if (request.url.path.endsWith('/animals')) {
            return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
          }
          if (request.url.path.endsWith('/simulator/health')) {
            return http.Response(jsonEncode(_simulatorHealthJson()), 200);
          }
          return http.Response(jsonEncode(_readingJson()), 200);
        }),
      );

      await tester.pumpWidget(app);
      await _tapAndSettle(tester, find.text('Sign in').first);
      await _enter(tester, const Key('login.email'), 'farmer@example.test');
      await _enter(tester, const Key('login.password'), 'long-enough-password');
      await _tapAndSettle(tester, find.byKey(const Key('login.submit')));
      await _enter(tester, const Key('otp.code'), '123456');
      await _tapAndSettle(tester, find.byKey(const Key('otp.verify')));

      expect(find.byKey(const Key('dashboard.manageFarms')), findsOneWidget);
      await _tapAndSettle(
        tester,
        find.byKey(const Key('dashboard.monitorLivestock')),
      );

      expect(find.text('Monitoring overview'), findsOneWidget);
      expect(find.text('North Farm'), findsOneWidget);
      expect(find.text('Latest persisted telemetry'), findsOneWidget);
    },
  );

  testWidgets('farm selector loads each selected farm inventory', (
    tester,
  ) async {
    final collarFarmIds = <String>[];
    final harness = _harness(
      farms: (_) async => http.Response(
        jsonEncode(
          _farmPage([
            _farmJson(id: 1, name: 'North Farm'),
            _farmJson(id: 2, name: 'South Farm'),
          ]),
        ),
        200,
      ),
      monitoring: (request) async {
        final farmId = request.url.path.split('/')[3];
        if (request.url.path.endsWith('/collars')) {
          collarFarmIds.add(farmId);
          final collar = _collarJson(
            id: farmId == '1' ? 101 : 201,
            farmId: int.parse(farmId),
          );
          return http.Response(jsonEncode(_pageJson([collar])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(
            jsonEncode(_pageJson([_animalJson(farmId: int.parse(farmId))])),
            200,
          );
        }
        return http.Response(jsonEncode(_readingJson()), 200);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('North Farm'), findsOneWidget);
    expect(find.byKey(const Key('monitoring.collar.101')), findsOneWidget);
    await tester.tap(find.byKey(const Key('monitoring.farm.selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('South Farm').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('monitoring.collar.201')), findsOneWidget);
    expect(collarFarmIds, ['1', '2']);
  });

  testWidgets(
    'collar list shows current animal while telemetry uses history assignment',
    (tester) async {
      final harness = _harness();
      addTearDown(harness.close);

      await _pumpDashboard(tester, harness);

      expect(find.text('Neck unit'), findsOneWidget);
      expect(
        find.textContaining('Currently assigned to Bessie'),
        findsOneWidget,
      );
      expect(
        find.text('Animal assigned when measured: Fern (tag T-72)'),
        findsOneWidget,
      );
      expect(
        find.text(
          'This historical assignment differs from the collar’s current assignment.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Tag T-21 · Cattle · Nguni'), findsOneWidget);
    },
  );

  testWidgets('latest telemetry displays persisted values with units', (
    tester,
  ) async {
    final harness = _harness();
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('Latest persisted telemetry'), findsOneWidget);
    expect(find.text('38.25 °C'), findsOneWidget);
    expect(find.text('42.5%'), findsOneWidget);
    expect(find.text('-25.7461, 28.1881'), findsOneWidget);
    expect(find.text('87.5%'), findsOneWidget);
    expect(find.text('-93 dBm'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
    expect(find.text('SIMULATED'), findsOneWidget);
    expect(find.textContaining('Last measurement'), findsOneWidget);
  });

  testWidgets('selecting another collar changes the displayed reading', (
    tester,
  ) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(
            jsonEncode(
              _pageJson([
                _collarJson(id: 11),
                _collarJson(id: 12, animalId: 22),
              ]),
            ),
            200,
          );
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson(_animalsJson())), 200);
        }
        final collarId = request.url.path.split('/')[5];
        return http.Response(
          jsonEncode(
            _readingJson(temperatureC: collarId == '12' ? 39.1 : 38.25),
          ),
          200,
        );
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);
    expect(find.text('38.25 °C'), findsOneWidget);

    await _tapAndSettle(tester, find.byKey(const Key('monitoring.collar.12')));

    expect(find.text('39.1 °C'), findsOneWidget);
  });

  testWidgets('missing latest reading reports unknown connectivity', (
    tester,
  ) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        return http.Response('', 404);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('No telemetry received'), findsOneWidget);
    expect(find.textContaining('connection status is unknown'), findsOneWidget);
    expect(
      find.textContaining('does not confirm that the device is offline'),
      findsOneWidget,
    );
  });

  testWidgets('nullable sensor values are shown as not reported', (
    tester,
  ) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        return http.Response(
          jsonEncode(
            _readingJson(
              gpsLatitude: null,
              gpsLongitude: null,
              activityPercent: null,
              temperatureC: null,
              batteryPercent: null,
              loraRssiDbm: null,
              esp32Status: null,
            ),
          ),
          200,
        );
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('Not reported'), findsAtLeastNWidgets(6));
  });

  testWidgets('collars without a current animal are clearly unassigned', (
    tester,
  ) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(
            jsonEncode(_pageJson([_collarJson(animalId: null)])),
            200,
          );
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        return http.Response(jsonEncode(_readingJson(animalId: null)), 200);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.textContaining('Unassigned collar'), findsOneWidget);
    expect(
      find.text(
        'Animal assigned when measured: No historical animal assignment recorded',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('No collar currently assigned'), findsOneWidget);
  });

  testWidgets('shows loading and empty farm states', (tester) async {
    final farmResponse = Completer<http.Response>();
    final harness = _harness(farms: (_) => farmResponse.future);
    addTearDown(harness.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        navigatorObservers: [harness.routeObserver],
        home: MonitoringDashboardScreen(
          controller: harness.controller,
          routeObserver: harness.routeObserver,
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('monitoring.loading.farms')), findsOneWidget);
    farmResponse.complete(http.Response(jsonEncode(_farmPage([])), 200));
    await tester.pumpAndSettle();
    expect(find.text('No farms available'), findsOneWidget);
  });

  testWidgets('shows forbidden and network failures as distinct states', (
    tester,
  ) async {
    final forbidden = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response('{}', 403);
        }
        return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
      },
    );
    addTearDown(forbidden.close);

    await _pumpDashboard(tester, forbidden);
    expect(find.text('Access denied'), findsOneWidget);
    expect(
      find.text(
        'You do not have permission to access this farm’s monitoring data.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows expired authentication distinctly', (tester) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        return http.Response('{}', 401);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('Sign-in required'), findsOneWidget);
    expect(
      find.text('Your session has ended. Please sign in again.'),
      findsOneWidget,
    );
  });

  testWidgets('shows server failures distinctly', (tester) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        return http.Response('{}', 503);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('Service unavailable'), findsOneWidget);
    expect(
      find.text(
        'SmartCollar is temporarily unavailable. Please try again later.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows network failures separately from device connectivity', (
    tester,
  ) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        throw http.ClientException('private network details');
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.text('Network unavailable'), findsOneWidget);
    expect(
      find.text(
        'Unable to reach SmartCollar. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('collar is offline'), findsNothing);
  });

  testWidgets('marks old readings stale at the configured threshold', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 1, 12);
    final harness = _harness(
      staleAfter: const Duration(minutes: 15),
      clock: () => now,
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        return http.Response(
          jsonEncode(
            _readingJson(measuredAt: now.subtract(const Duration(minutes: 16))),
          ),
          200,
        );
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.byKey(const Key('monitoring.telemetry.stale')), findsOneWidget);
    expect(
      find.text(
        'Stale telemetry: this measurement is at least 15 minutes old.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'shows simulator queue status and labels stale reports as unknown',
    (tester) async {
      final now = DateTime.utc(2026, 12, 1, 12);
      final harness = _harness(
        clock: () => now,
        simulatorGatewayStatusStaleAfter: const Duration(minutes: 2),
        gatewayHealth: (_) async => http.Response(
          jsonEncode(
            _simulatorHealthJson(
              lastReportedAt: now.subtract(const Duration(minutes: 3)),
              oldestPendingAt: now.subtract(const Duration(hours: 1)),
              lastSuccessfulSyncAt: now.subtract(const Duration(hours: 2)),
              queuedTelemetryCount: 6,
              rejectedTelemetryCount: 2,
            ),
          ),
          200,
        ),
      );
      addTearDown(harness.close);

      await _pumpDashboard(tester, harness);

      expect(find.text('Software simulated gateway'), findsOneWidget);
      expect(find.text('SOFTWARE SIMULATED'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.textContaining('Last report: 2'), findsOneWidget);
      expect(find.textContaining('Oldest queued measurement'), findsOneWidget);
      expect(
        find.textContaining('Last successful telemetry sync'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('monitoring.stale.simulatorGateway')),
        findsOneWidget,
      );
      expect(
        find.textContaining('current connectivity is unknown'),
        findsOneWidget,
      );
      expect(
        find.textContaining('physical gateway connectivity'),
        findsOneWidget,
      );
    },
  );

  testWidgets('shows rejected retry only when backend grants farm permission', (
    tester,
  ) async {
    var retryRequests = 0;
    var gatewayHealthRequests = 0;
    final eventUuid = 'f47ac10b-58cc-4372-a567-0e02b2c3d479';
    final harness = _harness(
      monitoring: (request) async {
        if (request.method == 'POST') {
          retryRequests++;
          expect(
            request.url.path,
            contains('/rejected-events/$eventUuid/retry'),
          );
          return http.Response(
            jsonEncode({
              'commandId': 'c47ac10b-58cc-4372-a567-0e02b2c3d479',
              'eventUuid': eventUuid,
              'status': 'PENDING',
              'requestedAt': '2026-12-01T11:59:00.000Z',
            }),
            202,
          );
        }
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson(_animalsJson())), 200);
        }
        return http.Response(jsonEncode(_readingJson()), 200);
      },
      gatewayHealth: (_) async {
        gatewayHealthRequests++;
        return http.Response(
          jsonEncode(
            _simulatorHealthJson(
              canRetryRejectedReadings: true,
              rejectedReadings: [
                {
                  'collarId': 11,
                  'eventUuid': eventUuid,
                  'reasonCode': 'INVALID_MEASUREMENT',
                  'status': retryRequests == 0 ? 'REJECTED' : 'RETRY_REQUESTED',
                  'lastReportedAt': '2026-12-01T11:59:00.000Z',
                },
              ],
            ),
          ),
          200,
        );
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(gatewayHealthRequests, greaterThan(0));
    expect(harness.controller.simulatorGatewayFailure, isNull);
    expect(
      harness.controller.simulatorGatewayHealth?.canRetryRejectedReadings,
      isTrue,
    );
    expect(
      harness.controller.simulatorGatewayHealth?.rejectedReadings,
      hasLength(1),
    );
    final retryButton = find.byKey(Key('monitoring.retry.$eventUuid'));
    expect(retryButton, findsOneWidget);
    await _tapAndSettle(tester, retryButton);
    expect(find.text('Request reading retry?'), findsOneWidget);
    await _tapAndSettle(tester, find.text('Request retry').last);

    expect(retryRequests, 1);
    expect(
      find.text('Retry requested; waiting for the simulator to check in.'),
      findsOneWidget,
    );
  });

  testWidgets('keeps rejected-reading retry hidden for read-only farm roles', (
    tester,
  ) async {
    const eventUuid = 'f47ac10b-58cc-4372-a567-0e02b2c3d479';
    final harness = _harness(
      gatewayHealth: (_) async => http.Response(
        jsonEncode(
          _simulatorHealthJson(
            canRetryRejectedReadings: false,
            rejectedReadings: [
              {
                'collarId': 11,
                'eventUuid': eventUuid,
                'reasonCode': 'INVALID_MEASUREMENT',
                'status': 'REJECTED',
                'lastReportedAt': '2026-12-01T11:59:00.000Z',
              },
            ],
          ),
        ),
        200,
      ),
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(find.textContaining('INVALID_MEASUREMENT'), findsOneWidget);
    expect(find.byKey(const Key('monitoring.retry.$eventUuid')), findsNothing);
  });

  testWidgets('does not present simulator health for physical collars', (
    tester,
  ) async {
    var simulatorHealthRequests = 0;
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(
            jsonEncode(_pageJson([_collarJson(collarType: 'PHYSICAL')])),
            200,
          );
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson(_animalsJson())), 200);
        }
        return http.Response(jsonEncode(_readingJson()), 200);
      },
      gatewayHealth: (_) async {
        simulatorHealthRequests++;
        return http.Response(jsonEncode(_simulatorHealthJson()), 200);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);

    expect(
      find.byKey(const Key('monitoring.simulatorGateway.panel')),
      findsNothing,
    );
    expect(simulatorHealthRequests, 0);
    expect(find.text('Latest persisted telemetry'), findsOneWidget);
  });

  testWidgets(
    'simulator status becomes stale as time advances without a new report',
    (tester) async {
      var now = DateTime.utc(2026, 12, 1, 12);
      final harness = _harness(
        clock: () => now,
        simulatorGatewayStatusStaleAfter: const Duration(seconds: 15),
        pollingInterval: const Duration(hours: 1),
        gatewayHealth: (_) async => http.Response(
          jsonEncode(_simulatorHealthJson(lastReportedAt: now)),
          200,
        ),
      );
      addTearDown(harness.close);

      await _pumpDashboard(tester, harness);
      expect(
        find.byKey(const Key('monitoring.stale.simulatorGateway')),
        findsNothing,
      );

      now = now.add(const Duration(seconds: 16));
      await tester.pump(const Duration(seconds: 16));

      expect(
        find.byKey(const Key('monitoring.stale.simulatorGateway')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'freshness changes to stale as time advances without a new reading',
    (tester) async {
      var now = DateTime.utc(2026, 12, 1, 12);
      final harness = _harness(
        staleAfter: const Duration(seconds: 15),
        pollingInterval: const Duration(hours: 1),
        clock: () => now,
        monitoring: (request) async {
          if (request.url.path.endsWith('/collars')) {
            return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
          }
          if (request.url.path.endsWith('/animals')) {
            return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
          }
          return http.Response(jsonEncode(_readingJson(measuredAt: now)), 200);
        },
      );
      addTearDown(harness.close);

      await _pumpDashboard(tester, harness);
      expect(find.byKey(const Key('monitoring.telemetry.stale')), findsNothing);

      now = now.add(const Duration(seconds: 16));
      await tester.pump(const Duration(seconds: 16));

      expect(
        find.byKey(const Key('monitoring.telemetry.stale')),
        findsOneWidget,
      );
    },
  );

  testWidgets('polls the selected collar without overlapping requests', (
    tester,
  ) async {
    var latestRequests = 0;
    var inventoryRequests = 0;
    final pendingRefresh = Completer<http.Response>();
    final harness = _harness(
      pollingInterval: const Duration(seconds: 1),
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          inventoryRequests++;
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          inventoryRequests++;
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        latestRequests++;
        if (latestRequests == 2) {
          return pendingRefresh.future;
        }
        return http.Response(jsonEncode(_readingJson()), 200);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);
    expect(latestRequests, 1);
    expect(inventoryRequests, 2);
    expect(harness.controller.isPolling, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(latestRequests, 2);
    await tester.pump(const Duration(seconds: 3));
    expect(latestRequests, 2);
    expect(inventoryRequests, 2);

    pendingRefresh.complete(http.Response(jsonEncode(_readingJson()), 200));
    await tester.pumpAndSettle();
    expect(latestRequests, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(latestRequests, 3);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'polling pauses when covered and stops when the screen is disposed',
    (tester) async {
      var latestRequests = 0;
      final harness = _harness(
        pollingInterval: const Duration(seconds: 1),
        monitoring: (request) async {
          if (request.url.path.endsWith('/collars')) {
            return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
          }
          if (request.url.path.endsWith('/animals')) {
            return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
          }
          latestRequests++;
          return http.Response(jsonEncode(_readingJson()), 200);
        },
      );
      addTearDown(harness.close);

      await _pumpDashboard(tester, harness);
      expect(latestRequests, 1);

      final context = tester.element(
        find.byKey(const Key('monitoring.dashboard')),
      );
      final otherRoute = Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Other')),
        ),
      );
      await tester.pumpAndSettle();
      expect(harness.controller.isPolling, isFalse);
      await tester.pump(const Duration(seconds: 3));
      expect(latestRequests, 1);

      Navigator.of(tester.element(find.text('Other'))).pop();
      await tester.pumpAndSettle();
      await otherRoute;
      expect(harness.controller.isPolling, isTrue);
      expect(latestRequests, 2);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(harness.controller.isPolling, isFalse);
      await tester.pump(const Duration(seconds: 3));
      expect(latestRequests, 2);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(harness.controller.isPolling, isTrue);
      expect(latestRequests, 3);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(harness.controller.isPolling, isFalse);
      await tester.pump(const Duration(seconds: 3));
      expect(latestRequests, 3);
    },
  );

  testWidgets(
    'collar changes queue a fresh request and discard old responses',
    (tester) async {
      var latestRequests = 0;
      final firstResponse = Completer<http.Response>();
      final harness = _harness(
        monitoring: (request) async {
          if (request.url.path.endsWith('/collars')) {
            return http.Response(
              jsonEncode(
                _pageJson([
                  _collarJson(id: 11),
                  _collarJson(id: 12, animalId: 22),
                ]),
              ),
              200,
            );
          }
          if (request.url.path.endsWith('/animals')) {
            return http.Response(jsonEncode(_pageJson(_animalsJson())), 200);
          }
          latestRequests++;
          if (latestRequests == 1) {
            return firstResponse.future;
          }
          return http.Response(
            jsonEncode(_readingJson(temperatureC: 39.5)),
            200,
          );
        },
      );
      addTearDown(harness.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          navigatorObservers: [harness.routeObserver],
          home: MonitoringDashboardScreen(
            controller: harness.controller,
            routeObserver: harness.routeObserver,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(latestRequests, 1);

      await tester.tap(find.byKey(const Key('monitoring.collar.12')));
      await tester.pump();
      expect(latestRequests, 1);

      firstResponse.complete(
        http.Response(jsonEncode(_readingJson(temperatureC: 36.1)), 200),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(latestRequests, 2);
      expect(find.text('39.5 °C'), findsOneWidget);
      expect(find.text('36.1 °C'), findsNothing);
    },
  );

  testWidgets('loads selected history range and shows charted numeric values', (
    tester,
  ) async {
    final from = DateTime.utc(2026, 12, 1, 10);
    final to = DateTime.utc(2026, 12, 1, 11);
    Uri? historyUri;
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        if (request.url.path.endsWith('/telemetry/latest')) {
          return http.Response(jsonEncode(_readingJson()), 200);
        }
        historyUri = request.url;
        return http.Response(
          jsonEncode(
            _historyPage([
              _readingJson(
                measuredAt: DateTime.utc(2026, 12, 1, 10, 15),
                animalId: 99,
                temperatureC: 38.1,
                activityPercent: 31,
              ),
              _readingJson(
                measuredAt: DateTime.utc(2026, 12, 1, 10, 45),
                temperatureC: 39.2,
                activityPercent: 67,
              ),
            ]),
          ),
          200,
        );
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);
    harness.controller.setHistoryRange(from: from, to: to);
    await tester.pump();
    await _tapAndSettle(
      tester,
      find.byKey(const Key('monitoring.history.load')),
    );

    expect(historyUri?.queryParameters['from'], '2026-12-01T10:00:00.000Z');
    expect(historyUri?.queryParameters['to'], '2026-12-01T11:00:00.000Z');
    expect(find.textContaining('Temperature 38.1 °C'), findsOneWidget);
    expect(find.textContaining('Temperature 39.2 °C'), findsOneWidget);
    expect(
      find.byKey(const Key('monitoring.history.temperature')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('monitoring.history.activity')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('monitoring.history.chart.Temperature')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('monitoring.history.chart.Activity')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('monitoring.history.gpsLatitude')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('monitoring.history.gpsLongitude')),
      findsOneWidget,
    );
    expect(find.textContaining('°C · 2 reported readings'), findsOneWidget);
    expect(
      find.textContaining('% · 2 reported readings'),
      findsAtLeastNWidgets(2),
    );
    expect(find.textContaining('Data origin SIMULATED'), findsWidgets);
    expect(
      find.textContaining('Animal at measurement: Animal ID 99'),
      findsOneWidget,
    );
    expect(find.text('Temperature'), findsWidgets);
    expect(find.text('Activity'), findsWidgets);
  });

  testWidgets('late history response is discarded after changing collars', (
    tester,
  ) async {
    final oldHistory = Completer<http.Response>();
    var historyRequests = 0;
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(
            jsonEncode(
              _pageJson([
                _collarJson(id: 11),
                _collarJson(id: 12, animalId: 22),
              ]),
            ),
            200,
          );
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson(_animalsJson())), 200);
        }
        if (request.url.path.endsWith('/telemetry/latest')) {
          return http.Response(jsonEncode(_readingJson()), 200);
        }
        historyRequests++;
        if (historyRequests == 1) {
          return oldHistory.future;
        }
        return http.Response(jsonEncode(_historyPage([])), 200);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);
    final pendingHistory = harness.controller.loadHistory();
    await harness.controller.selectCollar(12);
    oldHistory.complete(
      http.Response(jsonEncode(_historyPage([_readingJson()])), 200),
    );
    await pendingHistory;
    await tester.pumpAndSettle();

    expect(harness.controller.historyResponse, isNull);
    expect(harness.controller.hasLoadedHistory, isFalse);
  });

  testWidgets('empty history range is explicit', (tester) async {
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        if (request.url.path.endsWith('/telemetry/latest')) {
          return http.Response(jsonEncode(_readingJson()), 200);
        }
        return http.Response(jsonEncode(_historyPage([])), 200);
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);
    await _tapAndSettle(
      tester,
      find.byKey(const Key('monitoring.history.load')),
    );
    expect(find.text('No readings in this range'), findsOneWidget);
  });

  testWidgets('history request failures can be retried', (tester) async {
    var historyRequests = 0;
    final harness = _harness(
      monitoring: (request) async {
        if (request.url.path.endsWith('/collars')) {
          return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
        }
        if (request.url.path.endsWith('/animals')) {
          return http.Response(jsonEncode(_pageJson([_animalJson()])), 200);
        }
        if (request.url.path.endsWith('/telemetry/latest')) {
          return http.Response(jsonEncode(_readingJson()), 200);
        }
        historyRequests++;
        if (historyRequests == 1) {
          return http.Response('{}', 503);
        }
        return http.Response(
          jsonEncode(
            _historyPage([
              _readingJson(
                gpsLatitude: null,
                gpsLongitude: null,
                temperatureC: null,
                activityPercent: null,
                batteryPercent: null,
                loraRssiDbm: null,
              ),
            ]),
          ),
          200,
        );
      },
    );
    addTearDown(harness.close);

    await _pumpDashboard(tester, harness);
    await _tapAndSettle(
      tester,
      find.byKey(const Key('monitoring.history.load')),
    );
    expect(find.text('Service unavailable'), findsOneWidget);

    await _tapAndSettle(
      tester,
      find.byKey(const Key('monitoring.failure.retry')),
    );
    expect(
      find.text('No reported values in this range.'),
      findsAtLeastNWidgets(4),
    );
    expect(
      find.textContaining('No numeric sensor values were reported.'),
      findsOneWidget,
    );
  });
}

class _Harness {
  _Harness({
    required this.farmApiClient,
    required this.monitoringApiClient,
    required this.controller,
    required this.routeObserver,
  });

  final FarmApiClient farmApiClient;
  final MonitoringApiClient monitoringApiClient;
  final MonitoringController controller;
  final RouteObserver<ModalRoute<dynamic>> routeObserver;

  void close() {
    controller.dispose();
    farmApiClient.close();
    monitoringApiClient.close();
  }
}

_Harness _harness({
  Future<http.Response> Function(http.Request request)? farms,
  Future<http.Response> Function(http.Request request)? monitoring,
  Future<http.Response> Function(http.Request request)? gatewayHealth,
  Duration staleAfter = const Duration(minutes: 15),
  Duration simulatorGatewayStatusStaleAfter = const Duration(minutes: 2),
  Duration pollingInterval = const Duration(seconds: 30),
  DateTime Function()? clock,
}) {
  final farmApiClient = FarmApiClient(
    accessTokenProvider: () => 'synthetic-access-token',
    baseUrl: 'http://api.test',
    client: MockClient(
      farms ??
          (_) async => http.Response(jsonEncode(_farmPage([_farmJson()])), 200),
    ),
  );
  final monitoringApiClient = MonitoringApiClient(
    accessTokenProvider: () => 'synthetic-access-token',
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/simulator/health')) {
        return gatewayHealth?.call(request) ??
            http.Response(jsonEncode(_simulatorHealthJson()), 200);
      }
      if (monitoring != null) {
        return monitoring(request);
      }
      if (request.url.path.endsWith('/collars')) {
        return http.Response(jsonEncode(_pageJson([_collarJson()])), 200);
      }
      if (request.url.path.endsWith('/animals')) {
        return http.Response(jsonEncode(_pageJson(_animalsJson())), 200);
      }
      return http.Response(jsonEncode(_readingJson()), 200);
    }),
  );
  final routeObserver = RouteObserver<ModalRoute<dynamic>>();
  return _Harness(
    farmApiClient: farmApiClient,
    monitoringApiClient: monitoringApiClient,
    routeObserver: routeObserver,
    controller: MonitoringController(
      farmApiClient,
      monitoringApiClient,
      staleAfter: staleAfter,
      simulatorGatewayStatusStaleAfter: simulatorGatewayStatusStaleAfter,
      pollingInterval: pollingInterval,
      clock: clock,
    ),
  );
}

Future<void> _pumpDashboard(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      navigatorObservers: [harness.routeObserver],
      home: MonitoringDashboardScreen(
        controller: harness.controller,
        routeObserver: harness.routeObserver,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, Key key, String value) async {
  await tester.enterText(find.byKey(key), value);
  await tester.pump();
}

Map<String, Object?> _farmJson({int id = 1, String name = 'North Farm'}) => {
  'id': id,
  'name': name,
  'description': null,
  'addressLine': null,
  'locality': null,
  'region': null,
  'country': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, Object?> _farmPage(List<Map<String, Object?>> content) => {
  'content': content,
  'page': 0,
  'size': 100,
  'totalElements': content.length,
  'totalPages': content.isEmpty ? 0 : 1,
  'first': true,
  'last': true,
};

Map<String, Object?> _pageJson(List<Map<String, Object?>> content) => {
  'content': content,
  'page': 0,
  'size': 100,
  'totalElements': content.length,
  'totalPages': content.isEmpty ? 0 : 1,
  'first': true,
  'last': true,
};

Map<String, Object?> _historyPage(List<Map<String, Object?>> content) => {
  'content': content,
  'page': 0,
  'size': 20,
  'totalElements': content.length,
  'totalPages': content.isEmpty ? 0 : 1,
  'first': true,
  'last': true,
};

Map<String, Object?> _collarJson({
  int id = 11,
  int farmId = 1,
  int? animalId = 21,
  String collarType = 'SIMULATED',
}) => {
  'id': id,
  'farmId': farmId,
  'animalId': animalId,
  'collarType': collarType,
  'deviceIdentifier': 'device-$id',
  'name': 'Neck unit',
  'active': true,
  'lastSeenAt': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

List<Map<String, Object?>> _animalsJson() => [
  _animalJson(id: 21, name: 'Bessie', tagIdentifier: 'T-21'),
  _animalJson(id: 22, name: 'Fern', tagIdentifier: 'T-72'),
];

Map<String, Object?> _animalJson({
  int id = 21,
  int farmId = 1,
  String name = 'Bessie',
  String? tagIdentifier = 'T-21',
}) => {
  'id': id,
  'farmId': farmId,
  'name': name,
  'tagIdentifier': tagIdentifier,
  'species': 'Cattle',
  'breed': 'Nguni',
  'sex': 'FEMALE',
  'dateOfBirth': '2020-02-29',
  'notes': null,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, Object?> _readingJson({
  DateTime? measuredAt,
  int? animalId = 22,
  double? gpsLatitude = -25.7461,
  double? gpsLongitude = 28.1881,
  double? activityPercent = 42.5,
  double? temperatureC = 38.25,
  double? batteryPercent = 87.5,
  int? loraRssiDbm = -93,
  String? esp32Status = 'OK',
}) => {
  'eventUuid': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
  'measuredAt': measuredAt?.toIso8601String() ?? '2026-12-01T11:59:00Z',
  'receivedAt': '2026-12-01T11:59:01Z',
  'animalAssignment': animalId == null
      ? null
      : {
          'assignmentId': 4,
          'animalId': animalId,
          'startedAt': '2026-01-01T00:00:00Z',
          'endedAt': null,
        },
  'gpsLatitude': gpsLatitude,
  'gpsLongitude': gpsLongitude,
  'gpsFixStatus': gpsLatitude == null ? null : 'FIX_3D',
  'activityPercent': activityPercent,
  'movementState': activityPercent == null ? null : 'WALKING',
  'temperatureC': temperatureC,
  'batteryPercent': batteryPercent,
  'batteryCondition': batteryPercent == null ? null : 'NORMAL',
  'loraCommunicationStatus': loraRssiDbm == null ? null : 'CONNECTED',
  'loraRssiDbm': loraRssiDbm,
  'esp32Status': esp32Status,
  'dataOrigin': 'SIMULATED',
  'schemaVersion': 1,
};

Map<String, Object?> _simulatorHealthJson({
  DateTime? lastReportedAt,
  DateTime? oldestPendingAt,
  DateTime? lastSuccessfulSyncAt,
  int queuedTelemetryCount = 4,
  int rejectedTelemetryCount = 1,
  bool canRetryRejectedReadings = false,
  List<Map<String, Object?>> rejectedReadings = const [],
}) => {
  'collarId': 19,
  'farmId': 7,
  'gatewayMode': 'UNITY_SIMULATED',
  'gatewayType': 'SOFTWARE_SIMULATED',
  'gatewayId': 'a47ac10b-58cc-4372-a567-0e02b2c3d479',
  'gatewayName': 'North paddock gateway',
  'connectivityState': 'CONNECTED',
  'connectedCollarCount': 2,
  'lastReportedAt': (lastReportedAt ?? DateTime.utc(2026, 12, 1, 11, 59))
      .toIso8601String(),
  'queuedTelemetryCount': queuedTelemetryCount,
  'rejectedTelemetryCount': rejectedTelemetryCount,
  'oldestPendingAt': oldestPendingAt?.toIso8601String(),
  'lastSuccessfulSyncAt': lastSuccessfulSyncAt?.toIso8601String(),
  'gatewayPendingTelemetryCount': queuedTelemetryCount,
  'gatewayRejectedTelemetryCount': rejectedTelemetryCount,
  'gatewayOldestPendingAt': oldestPendingAt?.toIso8601String(),
  'gatewayLastSuccessfulSyncAt': lastSuccessfulSyncAt?.toIso8601String(),
  'gatewayLocalEventCount': 0,
  'synchronizationFailureCount': 0,
  'canRetryRejectedReadings': canRetryRejectedReadings,
  'rejectedReadings': rejectedReadings,
};
