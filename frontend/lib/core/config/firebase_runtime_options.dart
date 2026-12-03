import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

abstract final class FirebaseRuntimeOptions {
  static const _apiKey = String.fromEnvironment('SMARTCOLLAR_FIREBASE_API_KEY');
  static const _projectId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_PROJECT_ID',
  );
  static const _messagingSenderId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _webAppId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_WEB_APP_ID',
  );
  static const _androidAppId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_ANDROID_APP_ID',
  );
  static const _iosAppId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_IOS_APP_ID',
  );
  static const webVapidKey = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_WEB_VAPID_KEY',
  );
  static const webAuthDomain = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_WEB_AUTH_DOMAIN',
  );
  static const webMeasurementId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_WEB_MEASUREMENT_ID',
  );
  static const iosBundleId = String.fromEnvironment(
    'SMARTCOLLAR_FIREBASE_IOS_BUNDLE_ID',
  );

  static FirebaseOptions? get current {
    final appId = kIsWeb
        ? _webAppId
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => _androidAppId,
            TargetPlatform.iOS => _iosAppId,
            _ => '',
          };
    if (_apiKey.isEmpty ||
        _projectId.isEmpty ||
        _messagingSenderId.isEmpty ||
        appId.isEmpty) {
      return null;
    }

    return FirebaseOptions(
      apiKey: _apiKey,
      appId: appId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      authDomain: kIsWeb && webAuthDomain.isNotEmpty ? webAuthDomain : null,
      measurementId: kIsWeb && webMeasurementId.isNotEmpty
          ? webMeasurementId
          : null,
      iosBundleId:
          defaultTargetPlatform == TargetPlatform.iOS && iosBundleId.isNotEmpty
          ? iosBundleId
          : null,
    );
  }
}
