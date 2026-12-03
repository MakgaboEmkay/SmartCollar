import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../features/farms/application/farm_controller.dart';
import '../features/farms/data/farm_api_client.dart';
import '../features/farms/presentation/farm_list_screen.dart';
import '../features/monitoring/application/monitoring_controller.dart';
import '../features/monitoring/data/monitoring_api_client.dart';
import '../features/monitoring/presentation/monitoring_dashboard_screen.dart';
import '../features/herd_guardian/application/herd_guardian_controller.dart';
import '../features/herd_guardian/data/herd_guardian_api_client.dart';
import '../features/herd_guardian/presentation/herd_guardian_panel.dart';
import '../features/smartcare/application/smartcare_controller.dart';
import '../features/smartcare/data/smartcare_api_client.dart';
import '../features/smartcare/presentation/smartcare_animal_screen.dart';
import '../features/smartcare/presentation/smartcare_dashboard_screen.dart';
import '../features/smart_insights/application/smart_insights_controller.dart';
import '../features/smart_insights/data/smart_insights_api_client.dart';
import '../features/smart_insights/presentation/smart_insights_dashboard_screen.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/application/auth_session.dart';
import '../features/auth/data/auth_api_client.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/registration_screen.dart';
import '../features/auth/presentation/authenticated_home_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/notifications/application/push_notification_manager.dart';
import '../features/notifications/data/fcm_device_api_client.dart';
import '../features/notifications/data/push_messaging_gateway.dart';

class SmartCollarApp extends StatefulWidget {
  const SmartCollarApp({
    this.authApiClient,
    this.farmHttpClient,
    this.monitoringHttpClient,
    this.smartCareHttpClient,
    this.pushMessaging,
    super.key,
  });

  final AuthApiClient? authApiClient;
  final http.Client? farmHttpClient;
  final http.Client? monitoringHttpClient;
  final http.Client? smartCareHttpClient;
  final PushMessagingGateway? pushMessaging;

  @override
  State<SmartCollarApp> createState() => _SmartCollarAppState();
}

class _SmartCollarAppState extends State<SmartCollarApp> {
  late final AuthApiClient _authApiClient;
  late final FarmApiClient _farmApiClient;
  late final FarmController _farmController;
  late final http.Client _monitoringHttpClient;
  late final bool _ownsMonitoringHttpClient;
  late final MonitoringApiClient _monitoringApiClient;
  late final MonitoringController _monitoringController;
  late final HerdGuardianApiClient _herdGuardianApiClient;
  late final HerdGuardianController _herdGuardianController;
  late final http.Client _smartCareHttpClient;
  late final bool _ownsSmartCareHttpClient;
  late final SmartCareApiClient _smartCareApiClient;
  late final SmartCareDashboardController _smartCareDashboardController;
  late final SmartInsightsApiClient _smartInsightsApiClient;
  late final SmartInsightsController _smartInsightsController;
  late final AuthSession _session;
  late final PushNotificationManager? _pushNotificationManager;
  late final bool _ownsApiClient;
  late final bool _ownsFarmApiClient;
  late final GlobalKey<NavigatorState> _navigatorKey;
  late final RouteObserver<ModalRoute<dynamic>> _routeObserver;
  late final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey;
  PushAlertReference? _pendingPushAlert;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.authApiClient == null;
    _authApiClient =
        widget.authApiClient ?? AuthApiClient(client: http.Client());
    _session = AuthSession(_authApiClient);
    _navigatorKey = GlobalKey<NavigatorState>();
    _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
    _routeObserver = RouteObserver<ModalRoute<dynamic>>();
    _ownsFarmApiClient = widget.farmHttpClient == null;
    _farmApiClient = FarmApiClient(
      accessTokenProvider: _session.accessTokenProvider,
      client: widget.farmHttpClient,
      onUnauthorized: _session.logout,
    );
    _farmController = FarmController(_farmApiClient);
    _ownsMonitoringHttpClient = widget.monitoringHttpClient == null;
    _monitoringHttpClient = widget.monitoringHttpClient ?? http.Client();
    _monitoringApiClient = MonitoringApiClient(
      accessTokenProvider: _session.accessTokenProvider,
      client: _monitoringHttpClient,
      onUnauthorized: _session.logout,
    );
    _monitoringController = MonitoringController(
      _farmApiClient,
      _monitoringApiClient,
    );
    _herdGuardianApiClient = HerdGuardianApiClient(
      accessTokenProvider: _session.accessTokenProvider,
      client: _monitoringHttpClient,
      onUnauthorized: _session.logout,
    );
    _herdGuardianController = HerdGuardianController(
      _herdGuardianApiClient,
      _farmApiClient,
      () => _session.user?.id ?? 0,
    );
    _ownsSmartCareHttpClient = widget.smartCareHttpClient == null;
    _smartCareHttpClient = widget.smartCareHttpClient ?? http.Client();
    _smartCareApiClient = SmartCareApiClient(
      accessTokenProvider: _session.accessTokenProvider,
      client: _smartCareHttpClient,
      onUnauthorized: _session.logout,
    );
    _smartCareDashboardController = SmartCareDashboardController(
      farmApiClient: _farmApiClient,
      monitoringApiClient: _monitoringApiClient,
      smartCareApiClient: _smartCareApiClient,
      herdGuardianApiClient: _herdGuardianApiClient,
      currentUserId: () => _session.user?.id ?? 0,
    );
    _smartInsightsApiClient = SmartInsightsApiClient(
      accessTokenProvider: _session.accessTokenProvider,
      client: _monitoringHttpClient,
      onUnauthorized: _session.logout,
    );
    _smartInsightsController = SmartInsightsController(
      farmClient: _farmApiClient,
      insightsClient: _smartInsightsApiClient,
      farmPreference: () =>
          _monitoringController.selectedFarm?.id ??
          _smartCareDashboardController.selectedFarm?.id,
    );
    final pushMessaging = widget.pushMessaging;
    final pushPlatform = _pushPlatform;
    _pushNotificationManager = pushMessaging == null || pushPlatform == null
        ? null
        : PushNotificationManager(
            messaging: pushMessaging,
            apiClient: FcmDeviceApiClient(
              accessTokenProvider: _session.accessTokenProvider,
            ),
            installationStorage: SharedPreferencesPushInstallationStorage(),
            platform: pushPlatform,
          );
    final pushNotificationManager = _pushNotificationManager;
    if (pushNotificationManager != null) {
      _session.setBeforeLogout(
        (userId) => pushNotificationManager.deactivateForLogout(userId: userId),
      );
      pushNotificationManager.addListener(_handlePushStateChange);
      unawaited(
        pushNotificationManager.initialize(
          onForegroundMessage: _handleForegroundPush,
          onAlertOpened: _handlePushAlertOpened,
        ),
      );
    }
    _session.addListener(_handleSessionChange);
  }

  String? get _pushPlatform {
    if (kIsWeb) {
      return 'WEB';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'ANDROID',
      TargetPlatform.iOS => 'IOS',
      _ => null,
    };
  }

  void _handleSessionChange() {
    final isAuthenticated = _session.isAuthenticated;
    if (_wasAuthenticated && !isAuthenticated) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    } else if (!_wasAuthenticated && isAuthenticated) {
      unawaited(_resumePushNotifications());
    }
    _wasAuthenticated = isAuthenticated;
  }

  Future<void> _resumePushNotifications() async {
    final userId = _session.user?.id;
    if (userId == null) {
      return;
    }
    await _pushNotificationManager?.resumeForAuthenticatedUser(userId: userId);
    _openPendingPushAlert();
  }

  void _handlePushStateChange() {
    if (mounted) {
      setState(() {});
    }
  }

  void _handleForegroundPush(PushMessage message) {
    final alert = message.alert;
    if (alert == null) {
      return;
    }
    _scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('A SmartResponse alert needs your attention.'),
          action: SnackBarAction(
            label: 'View',
            onPressed: () {
              _pushNotificationManager?.reportOpened(alert);
              _handlePushAlertOpened(alert);
            },
          ),
        ),
      );
  }

  void _handlePushAlertOpened(PushAlertReference alert) {
    if (!_session.isAuthenticated) {
      _pendingPushAlert = alert;
      return;
    }
    unawaited(_navigateToPushAlert(alert));
  }

  void _openPendingPushAlert() {
    final pendingAlert = _pendingPushAlert;
    if (pendingAlert == null || !_session.isAuthenticated) {
      return;
    }
    _pendingPushAlert = null;
    unawaited(_navigateToPushAlert(pendingAlert));
  }

  Future<void> _navigateToPushAlert(PushAlertReference alert) async {
    await _monitoringController.loadFarms();
    if (!mounted || !_session.isAuthenticated) {
      return;
    }
    await _monitoringController.selectFarm(alert.farmId);
    if (_monitoringController.selectedFarm?.id != alert.farmId) {
      _showPushNavigationFailure();
      return;
    }
    await _herdGuardianController.loadFarm(alert.farmId);
    if (!mounted || !_session.isAuthenticated) {
      return;
    }
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => HerdGuardianAlertDetailScreen(
          controller: _herdGuardianController,
          alertId: alert.alertId,
        ),
      ),
    );
  }

  void _showPushNavigationFailure() {
    _scaffoldMessengerKey.currentState?.showSnackBar(
      const SnackBar(
        content: Text(
          'This alert is not available in your current farm access.',
        ),
      ),
    );
  }

  void _enablePushNotifications() {
    final manager = _pushNotificationManager;
    final userId = _session.user?.id;
    if (manager != null && userId != null) {
      unawaited(manager.enableForUser(userId: userId));
    }
  }

  void _disablePushNotifications() {
    final manager = _pushNotificationManager;
    final userId = _session.user?.id;
    if (manager != null && userId != null) {
      unawaited(manager.disableForUser(userId: userId));
    }
  }

  @override
  void dispose() {
    _session.removeListener(_handleSessionChange);
    _pushNotificationManager
      ?..removeListener(_handlePushStateChange)
      ..dispose();
    _monitoringController.dispose();
    _herdGuardianController.dispose();
    _smartCareDashboardController.dispose();
    _smartInsightsController.dispose();
    _farmController.dispose();
    _session.dispose();
    if (_ownsApiClient) {
      _authApiClient.close();
    }
    if (_ownsFarmApiClient) {
      _farmApiClient.close();
    }
    if (_ownsMonitoringHttpClient) {
      _monitoringHttpClient.close();
    }
    if (_ownsSmartCareHttpClient) {
      _smartCareHttpClient.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pushManager = _pushNotificationManager;
    final appListenable = pushManager == null
        ? _session
        : Listenable.merge([_session, pushManager]);
    return MaterialApp(
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      navigatorObservers: [_routeObserver],
      title: 'SmartCollar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AnimatedBuilder(
        animation: appListenable,
        builder: (context, _) {
          if (_session.isAuthenticated) {
            return AuthenticatedHomeScreen(
              user: _session.user!,
              onLogout: () => unawaited(_session.logout()),
              pushNotificationStatus:
                  pushManager?.statusMessage ??
                  'Push notifications are not configured for this app build.',
              onEnablePushNotifications:
                  pushManager == null ||
                      pushManager.state == PushRegistrationState.enabled
                  ? null
                  : _enablePushNotifications,
              onDisablePushNotifications:
                  pushManager?.state == PushRegistrationState.enabled
                  ? _disablePushNotifications
                  : null,
              onManageFarms: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FarmListScreen(controller: _farmController),
                ),
              ),
              onMonitorLivestock: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MonitoringDashboardScreen(
                    controller: _monitoringController,
                    routeObserver: _routeObserver,
                    herdGuardianController: _herdGuardianController,
                    onOpenSmartCareAnimal: (animal) {
                      final farmId = _monitoringController.selectedFarm?.id;
                      if (farmId == null) {
                        return;
                      }
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SmartCareAnimalScreen(
                            farmId: farmId,
                            animal: animal,
                            farmApiClient: _farmApiClient,
                            apiClient: _smartCareApiClient,
                            herdGuardianApiClient: _herdGuardianApiClient,
                            currentUserId: () => _session.user?.id ?? 0,
                            onDataChanged:
                                _smartCareDashboardController.refresh,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              onOpenSmartCare: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SmartCareDashboardScreen(
                    controller: _smartCareDashboardController,
                  ),
                ),
              ),
              onOpenSmartInsights: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SmartInsightsDashboardScreen(
                    controller: _smartInsightsController,
                  ),
                ),
              ),
            );
          }
          return HomeScreen(
            onLogin: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LoginScreen(session: _session),
              ),
            ),
            onRegister: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RegistrationScreen(session: _session),
              ),
            ),
          );
        },
      ),
    );
  }
}
