import 'dart:async';

import 'package:flutter/material.dart';

import '../application/farm_controller.dart';
import '../data/farm_models.dart';
import 'farm_details_screen.dart';
import 'farm_registration_screen.dart';

class FarmListScreen extends StatefulWidget {
  const FarmListScreen({required this.controller, super.key});

  final FarmController controller;

  @override
  State<FarmListScreen> createState() => _FarmListScreenState();
}

class _FarmListScreenState extends State<FarmListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.controller.loadFarms());
      }
    });
  }

  Future<void> _openRegistration() async {
    widget.controller.clearMessages();
    final createdFarm = await Navigator.of(context).push<FarmResponse>(
      MaterialPageRoute<FarmResponse>(
        builder: (_) => FarmRegistrationScreen(controller: widget.controller),
      ),
    );
    if (!mounted || createdFarm == null) {
      return;
    }
    await widget.controller.refreshFarms(createdFarm: createdFarm);
  }

  void _openDetails(FarmResponse farm) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            FarmDetailsScreen(controller: widget.controller, farmId: farm.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your farms'),
        actions: [
          TextButton.icon(
            key: const Key('farms.register.open'),
            onPressed: _openRegistration,
            icon: const Icon(Icons.add),
            label: const Text('Register farm'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) => RefreshIndicator(
            onRefresh: widget.controller.refreshFarms,
            child: ListView(
              key: const Key('farms.list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Farm management',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'View the farms you belong to or register a new farm.',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        if (widget.controller.successMessage != null) ...[
                          const SizedBox(height: 20),
                          _MessageCard(
                            key: const Key('farms.success'),
                            message: widget.controller.successMessage!,
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                          ),
                        ],
                        if (widget.controller.errorMessage != null) ...[
                          const SizedBox(height: 20),
                          _MessageCard(
                            key: const Key('farms.error'),
                            message: widget.controller.errorMessage!,
                            backgroundColor: colors.errorContainer,
                            foregroundColor: colors.onErrorContainer,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => widget.controller.refreshFarms(),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Try again'),
                            ),
                          ),
                        ],
                        if (widget.controller.isLoading &&
                            widget.controller.farms.isEmpty)
                          const SizedBox(
                            key: Key('farms.loading'),
                            height: 240,
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (widget.controller.farms.isEmpty &&
                            widget.controller.errorMessage == null)
                          _EmptyFarms(onRegister: _openRegistration)
                        else
                          ...widget.controller.farms.map(
                            (farm) => _FarmCard(
                              farm: farm,
                              onTap: () => _openDetails(farm),
                            ),
                          ),
                        if (widget.controller.isRefreshing)
                          const LinearProgressIndicator(
                            key: Key('farms.refreshing'),
                          ),
                        if (widget.controller.hasMore) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            key: const Key('farms.loadMore'),
                            onPressed: widget.controller.isLoadingMore
                                ? null
                                : widget.controller.loadMore,
                            icon: widget.controller.isLoadingMore
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.expand_more),
                            label: Text(
                              widget.controller.isLoadingMore
                                  ? 'Loading farms'
                                  : 'Load more farms',
                            ),
                          ),
                        ],
                        if (widget.controller.farms.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              '${widget.controller.farms.length} of '
                              '${widget.controller.totalElements} farms',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.farm, required this.onTap});

  final FarmResponse farm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final address = [
      farm.locality,
      farm.region,
      farm.country,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');

    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: ListTile(
        key: Key('farms.card.${farm.id}'),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            Icons.agriculture_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        title: Text(farm.name),
        subtitle: Text(
          address.isEmpty ? 'Farm details' : address,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _EmptyFarms extends StatelessWidget {
  const _EmptyFarms({required this.onRegister});

  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56),
      child: Column(
        children: [
          Icon(
            Icons.agriculture_outlined,
            size: 48,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text('No farms yet', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Register a farm to start building your workspace.'),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onRegister,
            icon: const Icon(Icons.add),
            label: const Text('Register your first farm'),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.backgroundColor,
    required this.foregroundColor,
    super.key,
  });

  final String message;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(message, style: TextStyle(color: foregroundColor)),
    );
  }
}
