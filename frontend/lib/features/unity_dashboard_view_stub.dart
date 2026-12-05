import 'package:flutter/material.dart';

Widget buildUnityDashboardView({
  required ValueChanged<String> onStatusChanged,
  required ValueChanged<String> onComponentSelected,
}) {
  return const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.view_in_ar_outlined, color: Colors.white70, size: 44),
          SizedBox(height: 14),
          Text(
            'Unity model is available in the Flutter web build.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    ),
  );
}

void sendUnityCommand(String command, Map<String, Object?> payload) {}
