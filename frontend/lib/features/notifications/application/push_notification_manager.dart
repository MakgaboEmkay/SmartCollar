import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/firebase_runtime_options.dart';
import '../data/fcm_device_api_client.dart';
import '../data/push_messaging_gateway.dart';

enum PushRegistrationState {
  unavailable,
  notEnabled,
  requestingPermission,
  denied,
  registering,
  enabled,
  failed,
}

class PushNotificationManager extends ChangeNotifier {
  static const _logoutDeactivationTimeout = Duration(seconds: 3);
  static const _logoutUnregisterTimeout = Duration(seconds: 2);

  factory PushNotificationManager({
    required PushMessagingGateway messaging,
    required FcmDeviceApiClient apiClient,
    required PushInstallationStorage installationStorage,
    required String platform,
  }) => PushNotificationManager._(
    messaging,
    apiClient,
    installationStorage,
    platform,
  );

  PushNotificationManager._(
    this._messaging,
    this._apiClient,
    this._installationStorage,
    this._platform,
  );

  final PushMessagingGateway _messaging;
  final FcmDeviceApiClient _apiClient;
  final PushInstallationStorage _installationStorage;
  final String _platform;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  PushRegistrationState state = PushRegistrationState.notEnabled;
  String? _errorMessage;
  int? _deviceId;
  bool _authenticated = false;
  bool _initialized = false;
  bool _supported = false;
  Completer<String>? _registrationCompleter;
  void Function(PushMessage message)? _onForegroundMessage;
  void Function(PushAlertReference alert)? _onAlertOpened;

  String get statusMessage => switch (state) {
    PushRegistrationState.unavailable =>
      'Push notifications are not configured for this app build.',
    PushRegistrationState.notEnabled => 'Push alerts are off on this device.',
    PushRegistrationState.requestingPermission =>
      'Waiting for notification permission.',
    PushRegistrationState.denied => 'Notification permission was not granted.',
    PushRegistrationState.registering =>
      'Registering this device for SmartResponse alerts.',
    PushRegistrationState.enabled =>
      'This device is registered for SmartResponse push alerts.',
    PushRegistrationState.failed =>
      _errorMessage ?? 'Push notification setup did not complete.',
  };

  Future<void> initialize({
    void Function(PushMessage message)? onForegroundMessage,
    void Function(PushAlertReference alert)? onAlertOpened,
  }) async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    _onForegroundMessage = onForegroundMessage;
    _onAlertOpened = onAlertOpened;
    try {
      if (!await _messaging.isSupported()) {
        state = PushRegistrationState.unavailable;
        notifyListeners();
        return;
      }
      _supported = true;
      _subscriptions
        ..add(_messaging.onForegroundMessage.listen(_handleForegroundMessage))
        ..add(_messaging.onMessageOpened.listen(_handleOpenedMessage))
        ..add(_messaging.onRegistered.listen(_handleRegisteredTarget));
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleOpenedMessage(initialMessage);
      }
    } on FirebaseException {
      _setFailed('Firebase messaging could not be initialized.');
    } on PlatformException {
      _setFailed('This device could not initialize push notifications.');
    }
  }

  Future<void> enableForUser({required int userId}) async {
    if (!_supported) {
      state = PushRegistrationState.unavailable;
      notifyListeners();
      return;
    }
    _authenticated = true;
    if (!await _retryPendingRevocations(userId)) {
      return;
    }
    state = PushRegistrationState.requestingPermission;
    _errorMessage = null;
    notifyListeners();
    try {
      final permission = await _messaging.requestPermission();
      if (!_isAllowed(permission)) {
        state = PushRegistrationState.denied;
        notifyListeners();
        return;
      }
      await _registerCurrentToken(saveConsent: true);
    } on FirebaseException {
      _setFailed('Firebase notification permission could not be requested.');
    } on PlatformException {
      _setFailed('This device could not request notification permission.');
    }
  }

  Future<void> resumeForAuthenticatedUser({required int userId}) async {
    _authenticated = true;
    if (!await _retryPendingRevocations(userId)) {
      return;
    }
    if (!_supported) {
      state = PushRegistrationState.unavailable;
      notifyListeners();
      return;
    }
    _handlePendingOpenedMessage();
    try {
      if (!await _installationStorage.hasOptedIn()) {
        state = PushRegistrationState.notEnabled;
        notifyListeners();
        return;
      }
      final permission = await _messaging.permissionStatus();
      if (!_isAllowed(permission)) {
        state = PushRegistrationState.denied;
        notifyListeners();
        return;
      }
      await _registerCurrentToken(saveConsent: false);
    } on FirebaseException {
      _setFailed('Firebase notification setup could not be resumed.');
    } on PlatformException {
      _setFailed('This device could not resume notification setup.');
    }
  }

  Future<void> disableForUser({required int userId}) async {
    try {
      await _installationStorage.setOptedIn(false);
    } on PlatformException {
      _setFailed('This device could not save the notification preference.');
      return;
    }
    await deactivateForLogout(userId: userId);
  }

  void reportOpened(PushAlertReference alert) {
    final deviceId = _deviceId;
    if (_authenticated && deviceId != null) {
      unawaited(_recordReceipt(deviceId, alert.notificationId, 'OPENED'));
    }
  }

  Future<void> deactivateForLogout({required int userId}) async {
    _authenticated = false;
    final deviceId = _deviceId;
    if (deviceId != null) {
      var pendingRevocationSaved = false;
      try {
        await _installationStorage
            .addPendingRevocation(userId, deviceId)
            .timeout(const Duration(seconds: 1));
        pendingRevocationSaved = true;
      } on Exception {
        _setFailed(
          'This device could not save its pending notification sign-out.',
        );
      }

      try {
        await _apiClient
            .deactivate(deviceId)
            .timeout(_logoutDeactivationTimeout);
        _deviceId = null;
        if (pendingRevocationSaved) {
          await _installationStorage.removePendingRevocation(userId, deviceId);
        }
      } on FcmDeviceApiException catch (error) {
        if (error.statusCode == 404) {
          _deviceId = null;
          if (pendingRevocationSaved) {
            await _removePendingRevocation(userId, deviceId);
          }
        } else {
          _setFailed(error.message);
        }
      } on TimeoutException {
        _setFailed(
          'Notification sign-out is taking too long; it will be retried.',
        );
      } on Exception {
        _setFailed(
          'Notification sign-out did not complete; it will be retried.',
        );
      }
    }

    try {
      await _messaging.unregister().timeout(_logoutUnregisterTimeout);
    } on FirebaseException {
      _setFailed('Firebase could not unregister this device.');
    } on PlatformException {
      _setFailed('This device could not unregister from push alerts.');
    } on TimeoutException {
      _setFailed('Firebase device unregistration timed out.');
    }
    if (state != PushRegistrationState.failed) {
      state = PushRegistrationState.notEnabled;
    }
    notifyListeners();
  }

  Future<bool> _retryPendingRevocations(int userId) async {
    List<int> deviceIds;
    try {
      deviceIds = await _installationStorage
          .pendingRevocations(userId)
          .timeout(const Duration(seconds: 1));
    } on Exception {
      _setFailed('Pending notification sign-outs could not be loaded.');
      return false;
    }

    var allRevoked = true;
    for (final deviceId in deviceIds) {
      try {
        await _apiClient
            .deactivate(deviceId)
            .timeout(_logoutDeactivationTimeout);
      } on FcmDeviceApiException catch (error) {
        if (error.statusCode != 404) {
          _setFailed('A previous notification sign-out will be retried.');
          allRevoked = false;
          continue;
        }
      } on Exception {
        _setFailed('A previous notification sign-out will be retried.');
        allRevoked = false;
        continue;
      }

      if (!await _removePendingRevocation(userId, deviceId)) {
        allRevoked = false;
      }
    }
    return allRevoked;
  }

  Future<bool> _removePendingRevocation(int userId, int deviceId) async {
    try {
      await _installationStorage.removePendingRevocation(userId, deviceId);
      return true;
    } on Exception {
      _setFailed('A completed notification sign-out could not be recorded.');
      return false;
    }
  }

  Future<void> _registerCurrentToken({required bool saveConsent}) async {
    state = PushRegistrationState.registering;
    _errorMessage = null;
    notifyListeners();
    try {
      if (kIsWeb && FirebaseRuntimeOptions.webVapidKey.isEmpty) {
        throw const FcmDeviceApiException(
          'Web push requires a deployment-provided VAPID key.',
        );
      }
      final completer = Completer<String>();
      _registrationCompleter = completer;
      await _messaging.register(
        vapidKey: kIsWeb ? FirebaseRuntimeOptions.webVapidKey : null,
        serviceWorkerScriptPath: kIsWeb ? 'firebase-messaging-sw.js' : null,
      );
      final fid = await completer.future.timeout(const Duration(seconds: 20));
      if (fid.trim().isEmpty) {
        throw const FcmDeviceApiException(
          'Firebase did not provide an installation target for this device.',
        );
      }
      final installationId = await _installationStorage.installationId();
      _deviceId = await _apiClient.register(
        installationId: installationId,
        platform: _platform,
        fid: fid,
      );
      if (saveConsent) {
        await _installationStorage.setOptedIn(true);
      }
      state = PushRegistrationState.enabled;
      _handlePendingOpenedMessage();
    } on TimeoutException {
      state = PushRegistrationState.failed;
      _errorMessage = 'Firebase did not finish registering this device.';
    } on FcmDeviceApiException catch (error) {
      state = PushRegistrationState.failed;
      _errorMessage = error.message;
    } on FirebaseException {
      state = PushRegistrationState.failed;
      _errorMessage = 'Firebase did not complete push notification setup.';
    } on PlatformException {
      state = PushRegistrationState.failed;
      _errorMessage = 'This device did not complete push notification setup.';
    } finally {
      _registrationCompleter = null;
    }
    notifyListeners();
  }

  void _handleRegisteredTarget(String fid) {
    if (!_authenticated ||
        (state != PushRegistrationState.registering &&
            state != PushRegistrationState.enabled) ||
        fid.trim().isEmpty) {
      return;
    }
    final completer = _registrationCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(fid);
      return;
    }
    unawaited(_registerRotatedToken(fid));
  }

  Future<void> _registerRotatedToken(String fid) async {
    try {
      final installationId = await _installationStorage.installationId();
      _deviceId = await _apiClient.register(
        installationId: installationId,
        platform: _platform,
        fid: fid,
      );
      state = PushRegistrationState.enabled;
      _errorMessage = null;
    } on FcmDeviceApiException catch (error) {
      state = PushRegistrationState.failed;
      _errorMessage = error.message;
    } on FirebaseException {
      state = PushRegistrationState.failed;
      _errorMessage = 'Firebase could not refresh this device registration.';
    } on PlatformException {
      state = PushRegistrationState.failed;
      _errorMessage = 'This device could not refresh its push registration.';
    }
    notifyListeners();
  }

  PushMessage? _pendingOpenedMessage;

  void _handleForegroundMessage(PushMessage message) {
    _onForegroundMessage?.call(message);
    final alert = message.alert;
    final deviceId = _deviceId;
    if (_authenticated && alert != null && deviceId != null) {
      unawaited(_recordReceipt(deviceId, alert.notificationId, 'RECEIVED'));
    }
  }

  void _handleOpenedMessage(PushMessage message) {
    final alert = message.alert;
    if (alert == null) {
      return;
    }
    _pendingOpenedMessage = message;
    _handlePendingOpenedMessage();
  }

  void _handlePendingOpenedMessage() {
    final message = _pendingOpenedMessage;
    final alert = message?.alert;
    if (alert == null) {
      return;
    }
    _pendingOpenedMessage = null;
    final deviceId = _deviceId;
    if (_authenticated && deviceId != null) {
      unawaited(_recordReceipt(deviceId, alert.notificationId, 'OPENED'));
    }
    _onAlertOpened?.call(alert);
  }

  Future<void> _recordReceipt(
    int deviceId,
    int notificationId,
    String event,
  ) async {
    try {
      await _apiClient.recordReceipt(
        deviceId: deviceId,
        notificationId: notificationId,
        event: event,
      );
    } on FcmDeviceApiException catch (error) {
      _errorMessage = error.message;
      state = PushRegistrationState.failed;
      notifyListeners();
    }
  }

  bool _isAllowed(PushPermission permission) =>
      permission == PushPermission.authorized ||
      permission == PushPermission.provisional;

  void _setFailed(String message) {
    state = PushRegistrationState.failed;
    _errorMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _apiClient.close();
    super.dispose();
  }
}

abstract interface class PushInstallationStorage {
  Future<String> installationId();

  Future<bool> hasOptedIn();

  Future<void> setOptedIn(bool optedIn);

  Future<void> addPendingRevocation(int userId, int deviceId);

  Future<List<int>> pendingRevocations(int userId);

  Future<void> removePendingRevocation(int userId, int deviceId);
}

class SharedPreferencesPushInstallationStorage
    implements PushInstallationStorage {
  static const _installationIdKey = 'smartcollar.push.installation-id';
  static const _optedInKey = 'smartcollar.push.opted-in';
  static const _pendingRevocationsKey = 'smartcollar.push.pending-revocations';

  @override
  Future<String> installationId() async {
    final preferences = await SharedPreferences.getInstance();
    final existing = preferences.getString(_installationIdKey);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final random = Random.secure();
    final generated = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await preferences.setString(_installationIdKey, generated);
    return generated;
  }

  @override
  Future<bool> hasOptedIn() async =>
      (await SharedPreferences.getInstance()).getBool(_optedInKey) ?? false;

  @override
  Future<void> setOptedIn(bool optedIn) async {
    await (await SharedPreferences.getInstance()).setBool(_optedInKey, optedIn);
  }

  @override
  Future<void> addPendingRevocation(int userId, int deviceId) async {
    _validateRevocationIds(userId, deviceId);
    final preferences = await SharedPreferences.getInstance();
    final entries = preferences.getStringList(_pendingRevocationsKey) ?? [];
    final entry = '$userId:$deviceId';
    if (!entries.contains(entry)) {
      entries.add(entry);
      await preferences.setStringList(_pendingRevocationsKey, entries);
    }
  }

  @override
  Future<List<int>> pendingRevocations(int userId) async {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId');
    }
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(_pendingRevocationsKey) ?? [])
        .map((entry) => entry.split(':'))
        .where((parts) => parts.length == 2 && parts.first == '$userId')
        .map((parts) => int.tryParse(parts.last))
        .whereType<int>()
        .where((deviceId) => deviceId > 0)
        .toSet()
        .toList(growable: false);
  }

  @override
  Future<void> removePendingRevocation(int userId, int deviceId) async {
    _validateRevocationIds(userId, deviceId);
    final preferences = await SharedPreferences.getInstance();
    final entries = preferences.getStringList(_pendingRevocationsKey) ?? [];
    if (entries.remove('$userId:$deviceId')) {
      await preferences.setStringList(_pendingRevocationsKey, entries);
    }
  }

  void _validateRevocationIds(int userId, int deviceId) {
    if (userId <= 0 || deviceId <= 0) {
      throw ArgumentError('User and device IDs must be positive.');
    }
  }
}
