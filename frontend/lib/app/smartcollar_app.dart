import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/theme/app_theme.dart';
import '../features/auth/application/auth_session.dart';
import '../features/auth/data/auth_api_client.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/registration_screen.dart';
import '../features/auth/presentation/authenticated_home_screen.dart';
import '../features/home/presentation/home_screen.dart';

class SmartCollarApp extends StatefulWidget {
  const SmartCollarApp({this.authApiClient, super.key});

  final AuthApiClient? authApiClient;

  @override
  State<SmartCollarApp> createState() => _SmartCollarAppState();
}

class _SmartCollarAppState extends State<SmartCollarApp> {
  late final AuthApiClient _authApiClient;
  late final AuthSession _session;
  late final bool _ownsApiClient;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.authApiClient == null;
    _authApiClient = widget.authApiClient ?? AuthApiClient(client: http.Client());
    _session = AuthSession(_authApiClient);
  }

  @override
  void dispose() {
    _session.dispose();
    if (_ownsApiClient) {
      _authApiClient.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
