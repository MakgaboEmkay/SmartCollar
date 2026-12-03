import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/firebase_runtime_options.dart';
import 'push_web_launch_stub.dart'
    if (dart.library.js_interop) 'push_web_launch_web.dart'
    as web_launch;

enum PushPermission {
  authorized,
  provisional,
  denied,
  notDetermined,
  restricted,
}

class PushMessage {
  const PushMessage(this.data);

  final Map<String, String> data;

  static PushMessage? fromWebLaunchUri(Uri uri) {
    final message = PushMessage({
      'notificationId': uri.queryParameters['pushNotificationId'] ?? '',
      'farmId': uri.queryParameters['pushFarmId'] ?? '',
      'alertId': uri.queryParameters['pushAlertId'] ?? '',
    });
    return message.alert == null ? null : message;
  }

  PushAlertReference? get alert {
    final notificationId = int.tryParse(data['notificationId'] ?? '');
    final farmId = int.tryParse(data['farmId'] ?? '');
    final alertId = int.tryParse(data['alertId'] ?? '');
    if (notificationId == null ||
        notificationId <= 0 ||
        farmId == null ||
        farmId <= 0 ||
        alertId == null ||
        alertId <= 0) {
      return null;
    }
    return PushAlertReference(
      notificationId: notificationId,
      farmId: farmId,
      alertId: alertId,
    );
  }
}

class PushAlertReference {
  const PushAlertReference({
    required this.notificationId,
    required this.farmId,
    required this.alertId,
  });

  final int notificationId;
  final int farmId;
  final int alertId;
}

abstract interface class PushMessagingGateway {
  Future<PushPermission> permissionStatus();

  Future<PushPermission> requestPermission();

  Future<bool> isSupported();

  Future<void> register({String? vapidKey, String? serviceWorkerScriptPath});

  Stream<String> get onRegistered;

  Stream<PushMessage> get onForegroundMessage;

  Stream<PushMessage> get onMessageOpened;

  Future<PushMessage?> getInitialMessage();

  Future<void> unregister();
}

class FirebasePushMessagingGateway implements PushMessagingGateway {
  FirebasePushMessagingGateway(this._messaging);

  final FirebaseMessaging _messaging;

  static Future<FirebasePushMessagingGateway?> initialize() async {
    final options = FirebaseRuntimeOptions.current;
    if (options == null) {
      return null;
    }
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
    }
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    return FirebasePushMessagingGateway(FirebaseMessaging.instance);
  }

  @override
  Future<PushPermission> permissionStatus() async => _mapPermission(
    (await _messaging.getNotificationSettings()).authorizationStatus,
  );

  @override
  Future<PushPermission> requestPermission() async => _mapPermission(
    (await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    )).authorizationStatus,
  );

  @override
  Future<bool> isSupported() => _messaging.isSupported();

  @override
  Future<void> register({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(deadline)) {
        if (await _messaging.getAPNSToken() != null) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (await _messaging.getAPNSToken() == null) {
        throw FirebaseException(
          plugin: 'firebase_messaging',
          code: 'apns-token-unavailable',
          message: 'The APNs token was not available for push registration.',
        );
      }
    }
    await _messaging.register(
      vapidKey: vapidKey,
      serviceWorkerScriptPath: serviceWorkerScriptPath,
    );
  }

  @override
  Stream<String> get onRegistered => _messaging.onRegistered;

  @override
  Stream<PushMessage> get onForegroundMessage =>
      FirebaseMessaging.onMessage.map(_toPushMessage);

  @override
  Stream<PushMessage> get onMessageOpened =>
      FirebaseMessaging.onMessageOpenedApp.map(_toPushMessage);

  @override
  Future<PushMessage?> getInitialMessage() async {
    if (kIsWeb) {
      final uri = web_launch.consumeWebLaunchUri();
      return uri == null ? null : PushMessage.fromWebLaunchUri(uri);
    }
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _toPushMessage(message);
  }

  @override
  Future<void> unregister() => _messaging.unregister();

  static PushMessage _toPushMessage(RemoteMessage message) =>
      PushMessage(message.data.map((key, value) => MapEntry(key, '$value')));

  static PushPermission _mapPermission(AuthorizationStatus status) =>
      switch (status) {
        AuthorizationStatus.authorized => PushPermission.authorized,
        AuthorizationStatus.provisional => PushPermission.provisional,
        AuthorizationStatus.denied => PushPermission.denied,
        AuthorizationStatus.notDetermined => PushPermission.notDetermined,
        AuthorizationStatus.deniedPermanently => PushPermission.denied,
      };
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  final options = FirebaseRuntimeOptions.current;
  if (options != null && Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: options);
  }
}
