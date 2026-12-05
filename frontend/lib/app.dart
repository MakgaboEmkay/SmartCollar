import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'data/smartcollar_api.dart';
import 'features/collar_simulation_screen.dart';
import 'features/collar_troubleshooting_screen.dart';
import 'features/farmer_dashboard_screen.dart';
import 'features/login_screen.dart';
import 'features/sensor_scanners_screen.dart';

enum _AppPage { dashboard, simulation, scanners, troubleshooting }

class SmartCollarApp extends StatefulWidget {
  const SmartCollarApp({
    required this.client,
    required this.apiBaseUrl,
    super.key,
  });

  final http.Client client;
  final String apiBaseUrl;

  @override
  State<SmartCollarApp> createState() => _SmartCollarAppState();
}

class _SmartCollarAppState extends State<SmartCollarApp> {
  String? _accessToken;
  String? _userName;
  _AppPage _page = _AppPage.dashboard;

  @override
  void dispose() {
    widget.client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF4F6F3),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF245C49),
        primary: const Color(0xFF245C49),
        secondary: const Color(0xFF719A72),
        surface: Colors.white,
      ),
      fontFamily: 'Roboto',
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE5EAE5)),
        ),
      ),
    );

    final dashboardApi = _accessToken == null
        ? null
        : DashboardApi(
            baseUrl: widget.apiBaseUrl,
            client: widget.client,
            accessTokenProvider: () => _accessToken,
            onUnauthorized: () {
              if (mounted) {
                setState(() {
                  _accessToken = null;
                  _userName = null;
                  _page = _AppPage.dashboard;
                });
              }
            },
          );

    return MaterialApp(
      title: 'SmartCollar',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: _accessToken == null
          ? LoginScreen(
              api: AuthApi(baseUrl: widget.apiBaseUrl, client: widget.client),
              onAuthenticated: (token, userName) {
                setState(() {
                  _accessToken = token;
                  _userName = userName;
                  _page = _AppPage.dashboard;
                });
              },
            )
          : switch (_page) {
              _AppPage.dashboard => FarmerDashboardScreen(
                  key: ValueKey('dashboard-$_accessToken'),
                  userName: _userName,
                  api: dashboardApi!,
                  onOpenSimulation: () {
                    setState(() => _page = _AppPage.simulation);
                  },
                  onOpenScanners: () {
                    setState(() => _page = _AppPage.scanners);
                  },
                  onOpenTroubleshooting: () {
                    setState(() => _page = _AppPage.troubleshooting);
                  },
                  onSignOut: _signOut,
                ),
              _AppPage.simulation => CollarSimulationScreen(
                  key: ValueKey('simulation-$_accessToken'),
                  api: dashboardApi!,
                  userName: _userName,
                  onOpenDashboard: () {
                    setState(() => _page = _AppPage.dashboard);
                  },
                  onOpenScanners: () {
                    setState(() => _page = _AppPage.scanners);
                  },
                  onOpenTroubleshooting: () {
                    setState(() => _page = _AppPage.troubleshooting);
                  },
                  onSignOut: _signOut,
                ),
              _AppPage.scanners => SensorScannersScreen(
                  key: ValueKey('scanners-$_accessToken'),
                  api: dashboardApi!,
                  userName: _userName,
                  onOpenDashboard: () {
                    setState(() => _page = _AppPage.dashboard);
                  },
                  onOpenSimulation: () {
                    setState(() => _page = _AppPage.simulation);
                  },
                  onOpenTroubleshooting: () {
                    setState(() => _page = _AppPage.troubleshooting);
                  },
                  onSignOut: _signOut,
                ),
              _AppPage.troubleshooting => CollarTroubleshootingScreen(
                  key: ValueKey('troubleshooting-$_accessToken'),
                  api: dashboardApi!,
                  userName: _userName,
                  onOpenDashboard: () {
                    setState(() => _page = _AppPage.dashboard);
                  },
                  onOpenSimulation: () {
                    setState(() => _page = _AppPage.simulation);
                  },
                  onOpenScanners: () {
                    setState(() => _page = _AppPage.scanners);
                  },
                  onSignOut: _signOut,
                ),
            },
    );
  }

  void _signOut() {
    setState(() {
      _accessToken = null;
      _userName = null;
      _page = _AppPage.dashboard;
    });
  }
}
