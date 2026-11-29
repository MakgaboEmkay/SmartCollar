import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../features/farms/application/farm_controller.dart';
import '../features/farms/data/farm_api_client.dart';
import '../features/farms/presentation/farm_list_screen.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/application/auth_session.dart';
import '../features/auth/data/auth_api_client.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/registration_screen.dart';
import '../features/auth/presentation/authenticated_home_screen.dart';
import '../features/home/presentation/home_screen.dart';

class SmartCollarApp extends StatefulWidget {
  const SmartCollarApp({this.authApiClient, this.farmHttpClient, super.key});

  final AuthApiClient? authApiClient;
  final http.Client? farmHttpClient;

  @override
  State<SmartCollarApp> createState() => _SmartCollarAppState();
}

class _SmartCollarAppState extends State<SmartCollarApp> {
  late final AuthApiClient _authApiClient;
  late final FarmApiClient _farmApiClient;
  late final FarmController _farmController;
  late final AuthSession _session;
  late final bool _ownsApiClient;
  late final bool _ownsFarmApiClient;
  late final GlobalKey<NavigatorState> _navigatorKey;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.authApiClient == null;
    _authApiClient =
        widget.authApiClient ?? AuthApiClient(client: http.Client());
    _session = AuthSession(_authApiClient);
    _navigatorKey = GlobalKey<NavigatorState>();
    _ownsFarmApiClient = widget.farmHttpClient == null;
    _farmApiClient = FarmApiClient(
      accessTokenProvider: _session.accessTokenProvider,
      client: widget.farmHttpClient,
      onUnauthorized: _session.logout,
    );
    _farmController = FarmController(_farmApiClient);
    _session.addListener(_handleSessionChange);
  }

  void _handleSessionChange() {
    final isAuthenticated = _session.isAuthenticated;
    if (_wasAuthenticated && !isAuthenticated) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    _wasAuthenticated = isAuthenticated;
  }

  @override
  void dispose() {
    _session.removeListener(_handleSessionChange);
    _farmController.dispose();
    _session.dispose();
    if (_ownsApiClient) {
      _authApiClient.close();
    }
    if (_ownsFarmApiClient) {
      _farmApiClient.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'SmartCollar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AnimatedBuilder(
        animation: _session,
        builder: (context, _) {
          if (_session.isAuthenticated) {
            return AuthenticatedHomeScreen(
              user: _session.user!,
              onLogout: _session.logout,
              onManageFarms: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FarmListScreen(controller: _farmController),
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
