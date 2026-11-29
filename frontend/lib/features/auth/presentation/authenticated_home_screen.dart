import 'package:flutter/material.dart';

import '../data/auth_models.dart';

class AuthenticatedHomeScreen extends StatelessWidget {
  const AuthenticatedHomeScreen({
    required this.user,
    required this.onManageFarms,
    required this.onLogout,
    super.key,
  });

  final UserProfileResponse user;
  final VoidCallback onManageFarms;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SmartCollar'),
        actions: [
          TextButton.icon(
            key: const Key('dashboard.logout'),
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.pets_rounded,
                        color: theme.colorScheme.primary,
                        size: 36,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Welcome, ${user.fullName}',
                        key: const Key('dashboard.welcome'),
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your SmartCollar workspace is ready.',
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 28),
                      const Divider(),
                      const SizedBox(height: 16),
                      _ProfileLine(
                        label: 'Email',
                        value: user.email,
                        key: const Key('dashboard.email'),
                      ),
                      if (user.phoneNumber != null &&
                          user.phoneNumber!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _ProfileLine(
                          label: 'Phone',
                          value: user.phoneNumber!,
                        ),
                      ],
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        key: const Key('dashboard.manageFarms'),
                        onPressed: onManageFarms,
                        icon: const Icon(Icons.agriculture_outlined),
                        label: const Text('Manage farms'),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF2EC),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          'Livestock monitoring features will be available '
                          'in a future SmartCollar milestone.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileLine extends StatelessWidget {
  const _ProfileLine({
    required this.label,
    required this.value,
    super.key,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        Expanded(child: SelectableText(value)),
      ],
    );
  }
}
