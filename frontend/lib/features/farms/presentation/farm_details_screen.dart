import 'dart:async';

import 'package:flutter/material.dart';

import '../application/farm_controller.dart';
import '../data/farm_models.dart';

class FarmDetailsScreen extends StatefulWidget {
  const FarmDetailsScreen({
    required this.controller,
    required this.farmId,
    super.key,
  });

  final FarmController controller;
  final int farmId;

  @override
  State<FarmDetailsScreen> createState() => _FarmDetailsScreenState();
}

class _FarmDetailsScreenState extends State<FarmDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.controller.loadFarm(widget.farmId));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Farm details')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) {
            if (widget.controller.isLoadingDetails) {
              return const Center(
                child: CircularProgressIndicator(
                  key: Key('farm.details.loading'),
                ),
              );
            }

            final farm = widget.controller.selectedFarm;
            if (farm == null || farm.id != widget.farmId) {
              return _DetailsError(
                message:
                    widget.controller.detailsErrorMessage ??
                    'Farm details are not available.',
                onRetry: () => widget.controller.loadFarm(widget.farmId),
              );
            }

            return _FarmDetails(farm: farm, colors: colors);
          },
        ),
      ),
    );
  }
}

class _FarmDetails extends StatelessWidget {
  const _FarmDetails({required this.farm, required this.colors});

  final FarmResponse farm;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final address = [
      farm.addressLine,
      farm.locality,
      farm.region,
      farm.country,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: colors.primaryContainer,
                        child: Icon(
                          Icons.agriculture_outlined,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          farm.name,
                          key: const Key('farm.details.name'),
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                    ],
                  ),
                  if (farm.description?.trim().isNotEmpty ?? false) ...[
                    const SizedBox(height: 20),
                    Text(
                      farm.description!,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),
                  Text(
                    'Address',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (address.isEmpty)
                    Text(
                      'No address has been added.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  else
                    ...address.map(
                      (part) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(part),
                      ),
                    ),
                  if (farm.createdAt != null) ...[
                    const SizedBox(height: 24),
                    _TimestampLine(
                      label: 'Created',
                      value: _formatTimestamp(farm.createdAt!),
                    ),
                  ],
                  if (farm.updatedAt != null) ...[
                    const SizedBox(height: 8),
                    _TimestampLine(
                      label: 'Last updated',
                      value: _formatTimestamp(farm.updatedAt!),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime value) {
    final local = value.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }
}

class _TimestampLine extends StatelessWidget {
  const _TimestampLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        Expanded(child: Text(value)),
      ],
    );
  }
}

class _DetailsError extends StatelessWidget {
  const _DetailsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('farm.details.retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
