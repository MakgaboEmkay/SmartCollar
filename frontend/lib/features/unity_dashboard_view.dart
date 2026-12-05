import 'package:flutter/widgets.dart';

import 'unity_dashboard_view_stub.dart'
    if (dart.library.html) 'unity_dashboard_view_web.dart' as platform;

class UnityDashboardView extends StatelessWidget {
  const UnityDashboardView({
    required this.onStatusChanged,
    required this.onComponentSelected,
    super.key,
  });

  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onComponentSelected;

  @override
  Widget build(BuildContext context) => platform.buildUnityDashboardView(
        onStatusChanged: onStatusChanged,
        onComponentSelected: onComponentSelected,
      );
}

void sendUnityCommand(
  String command, {
  Map<String, Object?> payload = const {},
}) {
  platform.sendUnityCommand(command, payload);
}
