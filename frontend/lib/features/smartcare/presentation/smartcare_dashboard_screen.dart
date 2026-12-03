import 'dart:async';

import 'package:flutter/material.dart';

import '../application/smartcare_controller.dart';
import 'smartcare_animal_screen.dart';

class SmartCareDashboardScreen extends StatefulWidget {
  const SmartCareDashboardScreen({required this.controller, super.key});

  final SmartCareDashboardController controller;

  @override
  State<SmartCareDashboardScreen> createState() =>
      _SmartCareDashboardScreenState();
}

class _SmartCareDashboardScreenState extends State<SmartCareDashboardScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SmartCare'),
        actions: [
          IconButton(
            key: const Key('smartCare.dashboard.refresh'),
            tooltip: 'Refresh SmartCare',
            onPressed:
                widget.controller.isLoading || widget.controller.isRefreshing
                ? null
                : () => unawaited(widget.controller.refresh()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) => _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final controller = widget.controller;
    if (controller.isLoading && controller.farms.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          key: Key('smartCare.dashboard.loading'),
        ),
      );
    }

    return RefreshIndicator(
      key: const Key('smartCare.dashboard.pullToRefresh'),
      onRefresh: controller.refresh,
      child: ListView(
        key: const Key('smartCare.dashboard.scroll'),
        padding: const EdgeInsets.all(20),
        children: [
          if (controller.isRefreshing) const LinearProgressIndicator(),
          if (controller.failureMessage != null)
            _FailureCard(
              message: controller.failureMessage!,
              onRetry: () => unawaited(controller.refresh()),
            ),
          if (controller.farms.isEmpty && !controller.isLoading)
            const _EmptyCard(
              key: Key('smartCare.dashboard.noFarms'),
              icon: Icons.agriculture_outlined,
              title: 'No farms available',
              message:
                  'A farm must be available to load animal health records.',
            )
          else ...[
            _DashboardIntro(controller: controller),
            const SizedBox(height: 16),
            _farmSelector(controller),
            if (controller.isLoading) ...[
              const SizedBox(height: 20),
              const LinearProgressIndicator(),
            ],
            if (controller.failureMessage == null &&
                controller.selectedFarm != null) ...[
              const SizedBox(height: 20),
              if (controller.animals.isEmpty && !controller.isLoading)
                const _EmptyCard(
                  key: Key('smartCare.dashboard.noAnimals'),
                  icon: Icons.pets_outlined,
                  title: 'No animals recorded',
                  message: 'This farm does not currently have animals to show.',
                )
              else ...[
                _summaryCards(controller),
                const SizedBox(height: 24),
                Text(
                  'Animals and health history',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                ...controller.animals.map(
                  (overview) => _AnimalOverviewCard(
                    overview: overview,
                    onOpen: () => _openAnimal(context, overview),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Recent health records',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                ..._recentRecords(controller),
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _farmSelector(SmartCareDashboardController controller) {
    return DropdownButtonFormField<int>(
      key: const Key('smartCare.dashboard.farmSelector'),
      isExpanded: true,
      initialValue: controller.selectedFarm?.id,
      decoration: const InputDecoration(
        labelText: 'Farm',
        prefixIcon: Icon(Icons.agriculture_outlined),
      ),
      items: controller.farms
          .map(
            (farm) =>
                DropdownMenuItem<int>(value: farm.id, child: Text(farm.name)),
          )
          .toList(growable: false),
      onChanged: controller.isLoading
          ? null
          : (farmId) {
              if (farmId != null) {
                unawaited(controller.selectFarm(farmId));
              }
            },
    );
  }

  Widget _summaryCards(SmartCareDashboardController controller) {
    final items = <_SummaryItem>[
      _SummaryItem(
        'Animals with profiles',
        '${controller.animalsWithProfiles} of ${controller.animals.length}',
        Icons.assignment_ind_outlined,
        caption: 'A missing profile is not a health assessment.',
      ),
      _SummaryItem(
        'Upcoming vaccinations',
        '${controller.upcomingVaccinations}',
        Icons.event_available_outlined,
      ),
      _SummaryItem(
        'Overdue vaccinations',
        '${controller.overdueVaccinations}',
        Icons.event_busy_outlined,
        caption: 'Requires attention',
        emphasis: controller.overdueVaccinations > 0,
      ),
      _SummaryItem(
        'Active treatments',
        '${controller.activeTreatments}',
        Icons.medical_services_outlined,
        caption: 'Based on recorded treatment dates.',
      ),
      _SummaryItem(
        'Upcoming vet appointments',
        '${controller.upcomingVeterinaryAppointments}',
        Icons.local_hospital_outlined,
        caption: 'From saved appointment reminders.',
      ),
      _SummaryItem(
        'Upcoming reminders',
        '${controller.upcomingReminders}',
        Icons.notifications_active_outlined,
      ),
      _SummaryItem(
        'Overdue reminders',
        '${controller.overdueReminders}',
        Icons.notifications_paused_outlined,
        caption: 'Requires attention',
        emphasis: controller.overdueReminders > 0,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 940
            ? 4
            : constraints.maxWidth >= 600
            ? 3
            : 2;
        return GridView.builder(
          key: const Key('smartCare.dashboard.metrics'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 144,
          ),
          itemBuilder: (context, index) => _SummaryCard(item: items[index]),
        );
      },
    );
  }

  List<Widget> _recentRecords(SmartCareDashboardController controller) {
    final records =
        controller.animals
            .expand(
              (overview) => overview.recentRecords.map(
                (record) => (overview.animal.name, record),
              ),
            )
            .toList()
          ..sort(
            (left, right) => right.$2.occurredAt.compareTo(left.$2.occurredAt),
          );
    if (records.isEmpty) {
      return const [
        _EmptyCard(
          key: Key('smartCare.dashboard.emptyRecords'),
          icon: Icons.history,
          title: 'No health records yet',
          message: 'Health notes will appear here when they are recorded.',
        ),
      ];
    }
    return records
        .take(8)
        .map(
          (entry) => Card(
            child: ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(entry.$2.title),
              subtitle: Text(
                '${entry.$1} · ${entry.$2.recordType} · '
                '${_formatDate(entry.$2.occurredAt)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openAnimal(
                context,
                controller.animals.firstWhere(
                  (overview) => overview.animal.id == entry.$2.animalId,
                ),
              ),
            ),
          ),
        )
        .toList(growable: false);
  }

  void _openAnimal(BuildContext context, SmartCareAnimalOverview overview) {
    final controller = widget.controller;
    final farm = controller.selectedFarm;
    if (farm == null) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SmartCareAnimalScreen(
          farmId: farm.id,
          animal: overview.animal,
          farmApiClient: controller.farmApiClient,
          apiClient: controller.apiClient,
          herdGuardianApiClient: controller.herdGuardianApiClient,
          currentUserId: controller.currentUserId,
          onDataChanged: controller.refresh,
        ),
      ),
    );
  }
}

class _DashboardIntro extends StatelessWidget {
  const _DashboardIntro({required this.controller});

  final SmartCareDashboardController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.favorite_outline, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Animal health records',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'View farmer- and veterinarian-provided records. '
                    'These records do not replace veterinary advice.',
                  ),
                  if (controller.selectedFarm != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Farm: ${controller.selectedFarm!.name}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimalOverviewCard extends StatelessWidget {
  const _AnimalOverviewCard({required this.overview, required this.onOpen});

  final SmartCareAnimalOverview overview;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final profile = overview.profile;
    return Card(
      key: Key('smartCare.dashboard.animal.${overview.animal.id}'),
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: const Icon(Icons.pets_outlined),
        title: Text(overview.animal.name),
        subtitle: Text(
          '${overview.animal.species} · '
          '${profile == null ? 'No health profile recorded' : _healthStatus(profile.healthStatus)}'
          '${overview.animal.tagIdentifier == null ? '' : ' · Tag ${overview.animal.tagIdentifier}'}',
        ),
        isThreeLine: true,
        trailing: FilledButton.tonal(
          key: Key('smartCare.dashboard.openAnimal.${overview.animal.id}'),
          onPressed: onOpen,
          child: const Text('Open history'),
        ),
      ),
    );
  }
}

class _SummaryItem {
  const _SummaryItem(
    this.title,
    this.value,
    this.icon, {
    this.caption = '',
    this.emphasis = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final String caption;
  final bool emphasis;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.item});

  final _SummaryItem item;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: item.emphasis ? colorScheme.errorContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(
              item.icon,
              color: item.emphasis
                  ? colorScheme.onErrorContainer
                  : colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    item.value,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (item.caption.isNotEmpty)
                    Text(
                      item.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FailureCard extends StatelessWidget {
  const _FailureCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('smartCare.dashboard.error'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('SmartCare could not load all farm records.'),
          const SizedBox(height: 4),
          Text(message),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('smartCare.dashboard.retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

String _healthStatus(String status) => switch (status) {
  'NOT_RECORDED' => 'No health status recorded',
  'REQUIRES_REVIEW' => 'Review required',
  'UNDER_CARE' => 'Under care',
  'STABLE' => 'Status recorded as stable',
  _ => status,
};

String _formatDate(DateTime dateTime) {
  final local = dateTime.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}
