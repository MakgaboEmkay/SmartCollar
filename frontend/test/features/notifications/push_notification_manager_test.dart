import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartcollar_frontend/features/notifications/application/push_notification_manager.dart';
import 'package:smartcollar_frontend/features/notifications/data/fcm_device_api_client.dart';
import 'package:smartcollar_frontend/features/notifications/data/push_messaging_gateway.dart';

void main() {
  test('parses valid alert references from a Web notification launch URL', () {
    final message = PushMessage.fromWebLaunchUri(
      Uri.parse(
        'https://app.test/?pushNotificationId=501&pushFarmId=20&pushAlertId=902',
      ),
    );

    expect(message?.alert?.notificationId, 501);
    expect(message?.alert?.farmId, 20);
    expect(message?.alert?.alertId, 902);
    expect(
      PushMessage.fromWebLaunchUri(
        Uri.parse('https://app.test/?pushNotificationId=invalid'),
      ),
      isNull,
    );
  });

  test(
    'registers a Firebase installation ID and routes authenticated alert opens',
    () async {
      final requests = <http.Request>[];
      final client = FcmDeviceApiClient(
        accessTokenProvider: () => 'test-access-token',
        baseUrl: 'https://api.test',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'POST' &&
              request.url.path == '/api/users/me/notification-devices') {
            expect(
              request.headers['authorization'],
              'Bearer test-access-token',
            );
            expect(jsonDecode(request.body), {
              'installationId': 'persistent-installation',
              'platform': 'ANDROID',
              'fid': 'firebase-installation-id',
            });
            return http.Response(
              jsonEncode({
                'deviceId': 74,
                'platform': 'ANDROID',
                'active': true,
              }),
              201,
            );
          }
          if (request.url.path.endsWith('/receipts')) {
            expect(jsonDecode(request.body), {
              'notificationId': 501,
              'event': 'OPENED',
            });
            return http.Response('', 204);
          }
          return http.Response('', 204);
        }),
      );
      final messaging = _FakePushMessagingGateway();
      final storage = _FakePushInstallationStorage();
      final openedAlerts = <PushAlertReference>[];
      final manager = PushNotificationManager(
        messaging: messaging,
        apiClient: client,
        installationStorage: storage,
        platform: 'ANDROID',
      );
      addTearDown(manager.dispose);
      addTearDown(messaging.dispose);
      await manager.initialize(onAlertOpened: openedAlerts.add);

      await manager.enableForUser(userId: 9);
      messaging.openedMessages.add(
        const PushMessage({
          'notificationId': '501',
          'farmId': '20',
          'alertId': '902',
        }),
      );
      await Future<void>.delayed(Duration.zero);

      expect(manager.state, PushRegistrationState.enabled);
      expect(storage.optedIn, isTrue);
      expect(messaging.registerCalls, 1);
      expect(openedAlerts.single.alertId, 902);
      expect(
        requests.any(
          (request) =>
              request.url.path ==
              '/api/users/me/notification-devices/74/receipts',
        ),
        isTrue,
      );
    },
  );

  test('denied permission does not register a device', () async {
    final messaging = _FakePushMessagingGateway()
      ..requestedPermission = PushPermission.denied;
    final client = FcmDeviceApiClient(
      accessTokenProvider: () => 'test-access-token',
      baseUrl: 'https://api.test',
      client: MockClient((_) async => http.Response('', 201)),
    );
    final manager = PushNotificationManager(
      messaging: messaging,
      apiClient: client,
      installationStorage: _FakePushInstallationStorage(),
      platform: 'WEB',
    );
    addTearDown(manager.dispose);
    addTearDown(messaging.dispose);
    await manager.initialize();

    await manager.enableForUser(userId: 9);

    expect(manager.state, PushRegistrationState.denied);
    expect(messaging.registerCalls, 0);
  });

  test(
    'sign-out deactivates the backend device and unregisters messaging',
    () async {
      final requests = <http.Request>[];
      final events = <String>[];
      final messaging = _FakePushMessagingGateway();
      messaging.events = events;
      final manager = PushNotificationManager(
        messaging: messaging,
        apiClient: FcmDeviceApiClient(
          accessTokenProvider: () => 'test-access-token',
          baseUrl: 'https://api.test',
          client: MockClient((request) async {
            requests.add(request);
            events.add(request.method == 'DELETE' ? 'deactivate' : 'register');
            if (request.method == 'POST') {
              return http.Response(jsonEncode({'deviceId': 88}), 201);
            }
            return http.Response('', 204);
          }),
        ),
        installationStorage: _FakePushInstallationStorage(),
        platform: 'IOS',
      );
      addTearDown(manager.dispose);
      addTearDown(messaging.dispose);
      await manager.initialize();
      await manager.enableForUser(userId: 9);

      await manager.deactivateForLogout(userId: 9);

      expect(requests.any((request) => request.method == 'DELETE'), isTrue);
      expect(messaging.unregisterCalls, 1);
      expect(
        events.indexOf('deactivate'),
        lessThan(events.indexOf('unregister')),
      );
      expect(manager.state, PushRegistrationState.notEnabled);
    },
  );

  test(
    'queues failed logout revocation and retries it on the next login',
    () async {
      final requests = <http.Request>[];
      final storage = _FakePushInstallationStorage();
      final messaging = _FakePushMessagingGateway();
      var failDeactivation = true;
      final manager = PushNotificationManager(
        messaging: messaging,
        apiClient: FcmDeviceApiClient(
          accessTokenProvider: () => 'test-access-token',
          baseUrl: 'https://api.test',
          client: MockClient((request) async {
            requests.add(request);
            if (request.method == 'DELETE' && failDeactivation) {
              throw http.ClientException('offline');
            }
            if (request.method == 'POST') {
              return http.Response(jsonEncode({'deviceId': 88}), 201);
            }
            return http.Response('', 204);
          }),
        ),
        installationStorage: storage,
        platform: 'ANDROID',
      );
      addTearDown(manager.dispose);
      addTearDown(messaging.dispose);
      await manager.initialize();
      await manager.enableForUser(userId: 9);

      await manager.deactivateForLogout(userId: 9);

      expect(await storage.pendingRevocations(9), [88]);
      expect(messaging.unregisterCalls, 1);

      failDeactivation = false;
      await manager.resumeForAuthenticatedUser(userId: 9);

      expect(await storage.pendingRevocations(9), isEmpty);
      expect(requests.where((request) => request.method == 'DELETE').length, 2);
      expect(manager.state, PushRegistrationState.enabled);
    },
  );
}

class _FakePushMessagingGateway implements PushMessagingGateway {
  final registeredTargets = StreamController<String>.broadcast(sync: true);
  final foregroundMessages = StreamController<PushMessage>.broadcast(
    sync: true,
  );
  final openedMessages = StreamController<PushMessage>.broadcast(sync: true);
  PushPermission requestedPermission = PushPermission.authorized;
  int registerCalls = 0;
  int unregisterCalls = 0;
  List<String>? events;

  @override
  Stream<String> get onRegistered => registeredTargets.stream;

  @override
  Stream<PushMessage> get onForegroundMessage => foregroundMessages.stream;

  @override
  Stream<PushMessage> get onMessageOpened => openedMessages.stream;

  @override
  Future<PushMessage?> getInitialMessage() async => null;

  @override
  Future<bool> isSupported() async => true;

  @override
  Future<PushPermission> permissionStatus() async => requestedPermission;

  @override
  Future<PushPermission> requestPermission() async => requestedPermission;

  @override
  Future<void> register({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    registerCalls++;
    registeredTargets.add('firebase-installation-id');
  }

  @override
  Future<void> unregister() async {
    unregisterCalls++;
    events?.add('unregister');
  }

  void dispose() {
    unawaited(registeredTargets.close());
    unawaited(foregroundMessages.close());
    unawaited(openedMessages.close());
  }
}

class _FakePushInstallationStorage implements PushInstallationStorage {
  bool optedIn = false;
  final Map<int, Set<int>> revocations = {};

  @override
  Future<String> installationId() async => 'persistent-installation';

  @override
  Future<bool> hasOptedIn() async => optedIn;

  @override
  Future<void> setOptedIn(bool value) async {
    optedIn = value;
  }

  @override
  Future<void> addPendingRevocation(int userId, int deviceId) async {
    revocations.putIfAbsent(userId, () => <int>{}).add(deviceId);
  }

  @override
  Future<List<int>> pendingRevocations(int userId) async =>
      revocations[userId]?.toList() ?? [];

  @override
  Future<void> removePendingRevocation(int userId, int deviceId) async {
    revocations[userId]?.remove(deviceId);
  }
}
