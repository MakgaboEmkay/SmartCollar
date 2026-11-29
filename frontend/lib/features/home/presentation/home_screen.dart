import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({this.onLogin, this.onRegister, super.key});

  final VoidCallback? onLogin;
  final VoidCallback? onRegister;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth < 600 ? 24.0 : 48.0;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 32,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(
                        constraints.maxWidth < 600 ? 28 : 64,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _BrandMark(color: theme.colorScheme.primary),
                          const SizedBox(height: 52),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF2EC),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              'LIVESTOCK CARE, CONNECTED',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'SmartCollar',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              fontSize: constraints.maxWidth < 600 ? 42 : 64,
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 18),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 620),
                            child: Text(
                              'A clearer view of your herd starts here. '
                              'SmartCollar is being built to support livestock '
                              'farmers with thoughtful, connected tools.',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontSize: 17,
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          const Divider(height: 1),
                          const SizedBox(height: 20),
                          Text(
                            'Your livestock workspace is taking shape.',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: const Color(0xFF53635B),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              FilledButton(
                                onPressed: onLogin,
                                child: const Text('Sign in'),
                              ),
                              OutlinedButton(
                                onPressed: onRegister,
                                child: const Text('Create an account'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.pets_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'SMARTCOLLAR',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: const Color(0xFF33483D),
                letterSpacing: 1.4,
              ),
        ),
      ],
    );
  }
}
