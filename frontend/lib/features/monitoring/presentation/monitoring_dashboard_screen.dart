import 'dart:async';

import 'package:flutter/material.dart';

import '../application/monitoring_controller.dart';
import '../data/monitoring_api_client.dart';
import '../data/monitoring_models.dart';
import '../../herd_guardian/application/herd_guardian_controller.dart';
import '../../herd_guardian/presentation/herd_guardian_panel.dart';
import 'telemetry_history_chart.dart';

class MonitoringDashboardScreen extends StatefulWidget {
  const MonitoringDashboardScreen({
    required this.controller,
    required this.routeObserver,
    this.herdGuardianController,
    this.onOpenSmartCareAnimal,
    super.key,
  });

  final MonitoringController controller;
  final RouteObserver<ModalRoute<dynamic>> routeObserver;
  final HerdGuardianController? herdGuardianController;
  final ValueChanged<AnimalResponse>? onOpenSmartCareAnimal;

  @override
  State<MonitoringDashboardScreen> createState() =>
      _MonitoringDashboardScreenState();
}

class _MonitoringDashboardScreenState extends State<MonitoringDashboardScreen>
    with WidgetsBindingObserver, RouteAware {
  ModalRoute<dynamic>? _route;
  bool _isRouteVisible = false;
  bool _isAppResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.controller.loadFarms());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<dynamic>(context);
    if (route == _route) {
      return;
    }
    if (_route != null) {
      widget.routeObserver.unsubscribe(this);
    }
    _route = route;
    if (route != null) {
      widget.routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPush() => _setRouteVisible(true);

  @override
  void didPopNext() => _setRouteVisible(true);

  @override
  void didPushNext() => _setRouteVisible(false);

  @override
  void didPop() => _setRouteVisible(false);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    _updatePolling();
  }

  void _setRouteVisible(bool visible) {
    _isRouteVisible = visible;
    _updatePolling();
  }

  void _updatePolling() {
    if (_isRouteVisible && _isAppResumed) {
      widget.controller.startPolling();
    } else {
      widget.controller.stopPolling();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.routeObserver.unsubscribe(this);
    widget.controller.stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Livestock monitoring'),
        actions: [
          IconButton(
            key: const Key('monitoring.refresh'),
            tooltip: 'Refresh monitoring data',
            onPressed:
                widget.controller.isLoadingFarms ||
                    widget.controller.isLoadingInventory
                ? null
                : () => unawaited(widget.controller.refresh()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) => RefreshIndicator(
            onRefresh: widget.controller.refresh,
            child: ListView(
              key: const Key('monitoring.dashboard'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Monitoring overview',
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Review saved collar readings for the farms you belong to.',
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 24),
                        if (widget.controller.isLoadingFarms &&
                            widget.controller.farms.isEmpty)
                          const _LoadingPanel(
                            key: Key('monitoring.loading.farms'),
                            label: 'Loading farms…',
                          ),
                        if (widget.controller.farmsFailure case final failure?)
                          _FailurePanel(
                            key: const Key('monitoring.error.farms'),
                            failure: failure,
                            onRetry: () =>
                                unawaited(widget.controller.loadFarms()),
                          ),
                        if (!widget.controller.isLoadingFarms &&
                            widget.controller.farmsFailure == null &&
                            widget.controller.farms.isEmpty)
                          const _InformationPanel(
                            key: Key('monitoring.empty.farms'),
                            icon: Icons.agriculture_outlined,
                            title: 'No farms available',
                            message: 'No farms are associated with this account yet.',
                          ),
                        if (widget.controller.farms.isNotEmpty) ...[
                          _FarmSelector(controller: widget.controller),
                          const SizedBox(height: 24),
                          if (widget.controller.isLoadingInventory)
                            const _LoadingPanel(
                              key: Key('monitoring.loading.inventory'),
                              label: 'Loading collars and animals…',
                            ),
                          if (widget.controller.inventoryFailure
                              case final failure?)
                            _FailurePanel(
                              key: const Key('monitoring.error.inventory'),
                              failure: failure,
                              onRetry: () =>
                                  unawaited(widget.controller.retryInventory()),
                            ),
                          if (!widget.controller.isLoadingInventory &&
                              widget.controller.inventoryFailure == null)
                            _FarmInventory(
                              controller: widget.controller,
                              herdGuardianController:
                                  widget.herdGuardianController,
                              onOpenSmartCareAnimal:
                                  widget.onOpenSmartCareAnimal,
                            ),
                        ],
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

class _FarmSelector extends StatelessWidget {
  const _FarmSelector({required this.controller});

  final MonitoringController controller;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Farm',
        border: OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          key: const Key('monitoring.farm.selector'),
          isExpanded: true,
          value: controller.selectedFarm?.id,
          items: controller.farms
              .map(
                (farm) => DropdownMenuItem<int>(
                  value: farm.id,
                  child: Text(farm.name),
                ),
              )
              .toList(growable: false),
          onChanged: controller.isLoadingInventory
              ? null
              : (farmId) {
                  if (farmId != null) {
                    unawaited(controller.selectFarm(farmId));
                  }
                },
        ),
      ),
    );
  }
}

class _FarmInventory extends StatelessWidget {
  const _FarmInventory({
    required this.controller,
    required this.herdGuardianController,
    required this.onOpenSmartCareAnimal,
  });

  final MonitoringController controller;
  final HerdGuardianController? herdGuardianController;
  final ValueChanged<AnimalResponse>? onOpenSmartCareAnimal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Collars', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (controller.collars.isEmpty)
          const _InformationPanel(
            key: Key('monitoring.empty.collars'),
            icon: Icons.sensors_off_outlined,
            title: 'No collars registered',
            message: 'This farm does not have any collars to monitor.',
          )
        else
          ...controller.collars.map(
            (collar) => _CollarCard(
              key: Key('monitoring.collar.${collar.id}'),
              collar: collar,
              currentAnimal: controller.currentAnimalFor(collar),
              selected: controller.selectedCollar?.id == collar.id,
              onTap: () => unawaited(controller.selectCollar(collar.id)),
            ),
          ),
        if (controller.collars.isNotEmpty &&
            controller.selectedCollar != null) ...[
          const SizedBox(height: 24),
          _LatestTelemetryPanel(controller: controller),
          if (controller.selectedCollar?.collarType == 'SIMULATED') ...[
            const SizedBox(height: 16),
            _SimulatorGatewayStatusPanel(controller: controller),
            const SizedBox(height: 16),
          ],
          _TelemetryHistoryPanel(controller: controller),
        ],
        if (controller.animals.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Animals in this farm', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          ...controller.animals.map(
            (animal) => _AnimalCard(
              animal: animal,
              collar: _currentCollarForAnimal(controller, animal.id),
              onOpenSmartCare: onOpenSmartCareAnimal == null
                  ? null
                  : () => onOpenSmartCareAnimal!(animal),
            ),
          ),
        ],
        if (herdGuardianController case final guardianController?) ...[
          const SizedBox(height: 24),
          HerdGuardianPanel(
            monitoringController: controller,
            controller: guardianController,
          ),
        ],
      ],
    );
  }

  CollarResponse? _currentCollarForAnimal(
    MonitoringController controller,
    int animalId,
  ) {
    for (final collar in controller.collars) {
      if (collar.animalId == animalId) {
        return collar;
      }
    }
    return null;
  }
}

class _CollarCard extends StatelessWidget {
  const _CollarCard({
    required this.collar,
    required this.currentAnimal,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final CollarResponse collar;
  final AnimalResponse? currentAnimal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentAssignment = collar.animalId == null
        ? 'Unassigned collar'
        : currentAnimal == null
        ? 'Currently assigned to animal #${collar.animalId}'
        : 'Currently assigned to ${_animalLabel(currentAnimal!)}';

    return Card(
      color: selected ? theme.colorScheme.primaryContainer : null,
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(Icons.sensors_rounded, color: theme.colorScheme.primary),
        title: Text(
          collar.name?.trim().isNotEmpty == true
              ? collar.name!
              : 'Collar #${collar.id}',
        ),
        subtitle: Text(
          '$currentAssignment\n'
          'Type: ${collar.collarType} · Device: '
          '${collar.deviceIdentifier ?? 'Not reported'}',
        ),
        isThreeLine: true,
        trailing: Icon(
          selected ? Icons.radio_button_checked : Icons.chevron_right,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _AnimalCard extends StatelessWidget {
  const _AnimalCard({
    required this.animal,
    required this.collar,
    required this.onOpenSmartCare,
  });

  final AnimalResponse animal;
  final CollarResponse? collar;
  final VoidCallback? onOpenSmartCare;

  @override
  Widget build(BuildContext context) {
    final currentCollar = collar;
    final details = <String>[
      animal.tagIdentifier == null
          ? 'Animal #${animal.id}'
          : 'Tag ${animal.tagIdentifier}',
      animal.species,
      if (animal.breed?.trim().isNotEmpty == true) animal.breed!,
      if (animal.sex?.trim().isNotEmpty == true) animal.sex!,
      if (animal.dateOfBirth != null)
        'Date of birth ${_formatDate(animal.dateOfBirth!)}',
      if (animal.notes?.trim().isNotEmpty == true) animal.notes!,
    ];
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: const Icon(Icons.pets_outlined),
        title: Text(animal.name),
        subtitle: Text(
          '${details.join(' · ')}\n'
          '${currentCollar == null ? 'No collar currently assigned' : 'Currently assigned to collar #${currentCollar.id}'}',
        ),
        isThreeLine: true,
        trailing: onOpenSmartCare == null
            ? null
            : IconButton(
                key: Key('monitoring.animal.smartCare.${animal.id}'),
                tooltip: 'Open ${animal.name} health history',
                onPressed: onOpenSmartCare,
                icon: const Icon(Icons.health_and_safety_outlined),
              ),
      ),
    );
  }
}

class _LatestTelemetryPanel extends StatelessWidget {
  const _LatestTelemetryPanel({required this.controller});

  final MonitoringController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCollar = controller.selectedCollar!;
    final reading = controller.latestReading;

    return Card(
      key: const Key('monitoring.telemetry.panel'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Latest persisted telemetry',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  key: const Key('monitoring.telemetry.retry'),
                  tooltip: 'Refresh this collar',
                  onPressed: controller.isLoadingLatest
                      ? null
                      : () => unawaited(controller.retryLatest()),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Text(
              'Collar #${selectedCollar.id} · values retrieved from the backend.',
              style: theme.textTheme.bodyMedium,
            ),
            if (controller.isLoadingLatest) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(
                key: Key('monitoring.loading.latest'),
              ),
            ] else if (controller.latestFailure case final failure?) ...[
              const SizedBox(height: 16),
              _FailurePanel(
                key: const Key('monitoring.error.latest'),
                failure: failure,
                onRetry: () => unawaited(controller.retryLatest()),
              ),
            ] else if (controller.hasLoadedLatest && reading == null) ...[
              const SizedBox(height: 16),
              const _InformationPanel(
                key: Key('monitoring.empty.latest'),
                icon: Icons.help_outline,
                title: 'No telemetry received',
                message: 'No saved reading is available for this collar. Its connection status is unknown; an empty reading does not confirm that the device is offline.',
              ),
            ] else if (reading != null) ...[
              const SizedBox(height: 16),
              if (controller.isLatestTelemetryStale)
                _StaleNotice(staleAfter: controller.staleAfter),
              if (!controller.isLatestTelemetryStale)
                _RecentNotice(staleAfter: controller.staleAfter),
              const SizedBox(height: 8),
              _ReadingAnimalAssignment(
                reading: reading,
                animal: controller.animalForReading(reading),
                currentAnimalId: selectedCollar.animalId,
              ),
              const Divider(height: 28),
              _TelemetryValue(
                label: 'Body temperature',
                value: reading.temperatureC == null
                    ? 'Not reported'
                    : '${_number(reading.temperatureC!)} °C',
              ),
              _TelemetryValue(
                label: 'Activity',
                value: reading.activityPercent == null
                    ? 'Not reported'
                    : '${_number(reading.activityPercent!)}%',
                detail: 'Movement: ${reading.movementState ?? 'Not reported'}',
              ),
              _TelemetryValue(
                label: 'GPS location',
                value:
                    reading.gpsLatitude == null || reading.gpsLongitude == null
                    ? 'Not reported'
                    : '${_number(reading.gpsLatitude!)}, '
                          '${_number(reading.gpsLongitude!)}',
                detail: 'GPS fix: ${reading.gpsFixStatus ?? 'Not reported'}',
              ),
              _TelemetryValue(
                label: 'Battery',
                value: reading.batteryPercent == null
                    ? 'Not reported'
                    : '${_number(reading.batteryPercent!)}%',
                detail:
                    'Condition: ${reading.batteryCondition ?? 'Not reported'}',
              ),
              _TelemetryValue(
                label: 'LoRa signal strength',
                value: reading.loraRssiDbm == null
                    ? 'Not reported'
                    : '${reading.loraRssiDbm} dBm',
                detail:
                    'LoRa-reported communication status: ${reading.loraCommunicationStatus ?? 'Not reported'}',
              ),
              _TelemetryValue(
                label: 'ESP32-reported status',
                value: reading.esp32Status ?? 'Not reported',
              ),
              _TelemetryValue(
                label: 'Last measurement',
                value: _formatTimestamp(reading.measuredAt),
              ),
              _TelemetryValue(
                label: 'Data origin',
                value: reading.dataOrigin,
                detail: 'Schema version: ${reading.schemaVersion}',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SimulatorGatewayStatusPanel extends StatelessWidget {
  const _SimulatorGatewayStatusPanel({required this.controller});

  final MonitoringController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final health = controller.simulatorGatewayHealth;
    final registeredGateway = health?.gatewayId != null;
    final reportIsStale = controller.isSimulatorGatewayStatusStale;
    return Card(
      key: const Key('monitoring.simulatorGateway.panel'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    registeredGateway
                        ? 'Software simulated gateway'
                        : 'SmartConnect simulator status',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Chip(
                  label: Text(
                    registeredGateway
                        ? 'SOFTWARE SIMULATED'
                        : 'UNITY SIMULATED',
                  ),
                ),
              ],
            ),
            const Text(
              'This is the latest status reported to the backend by the Unity simulator. '
              'It does not represent live physical gateway connectivity or LoRa hardware.',
            ),
            if (controller.isLoadingSimulatorGatewayHealth) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(
                key: Key('monitoring.loading.simulatorGateway'),
              ),
            ] else if (controller.simulatorGatewayFailure
                case final failure?) ...[
              const SizedBox(height: 16),
              _FailurePanel(
                key: const Key('monitoring.error.simulatorGateway'),
                failure: failure,
                onRetry: () => unawaited(controller.refreshLatest()),
              ),
            ] else if (controller.hasLoadedSimulatorGatewayHealth &&
                health == null) ...[
              const SizedBox(height: 12),
              const Text(
                'No simulator status has been reported. Current connectivity is unknown.',
                key: Key('monitoring.empty.simulatorGateway'),
              ),
            ] else if (health != null) ...[
              const SizedBox(height: 12),
              if (controller.isSimulatorGatewayStatusStale)
                Text(
                  'This status snapshot is stale; current connectivity is unknown.',
                  key: const Key('monitoring.stale.simulatorGateway'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              _TelemetryValue(
                label: 'Gateway identity',
                value: health.gatewayName ?? health.gatewayId ?? 'Unassigned',
                detail: health.gatewayId,
              ),
              _TelemetryValue(
                label: 'Gateway connectivity',
                value: !reportIsStale && health.connectivityState == 'CONNECTED'
                    ? 'Connected'
                    : 'Unknown',
              ),
              _TelemetryValue(
                label: 'Connected collars',
                value: reportIsStale
                    ? 'Unknown'
                    : '${health.connectedCollarCount}',
                detail: reportIsStale
                    ? 'Last report: ${health.connectedCollarCount}'
                    : null,
              ),
              _TelemetryValue(
                label: 'Last backend report',
                value: health.lastReportedAt == null
                    ? 'Not reported'
                    : _formatTimestamp(health.lastReportedAt!),
              ),
              _TelemetryValue(
                label: 'Pending telemetry',
                value: '${health.gatewayPendingTelemetryCount}',
                detail: 'For selected collar: ${health.queuedTelemetryCount}',
              ),
              _TelemetryValue(
                label: 'Rejected readings',
                value: '${health.gatewayRejectedTelemetryCount}',
                detail: 'For selected collar: ${health.rejectedTelemetryCount}',
              ),
              _TelemetryValue(
                label: 'Oldest queued measurement',
                value: health.gatewayOldestPendingAt == null
                    ? (health.gatewayPendingTelemetryCount == 0
                          ? 'None'
                          : 'Not reported')
                    : _formatTimestamp(health.gatewayOldestPendingAt!),
              ),
              _TelemetryValue(
                label: 'Last successful telemetry sync',
                value: health.gatewayLastSuccessfulSyncAt == null
                    ? 'Not reported'
                    : _formatTimestamp(health.gatewayLastSuccessfulSyncAt!),
              ),
              _TelemetryValue(
                label: 'Local test events',
                value: '${health.gatewayLocalEventCount}',
                detail: 'These are simulator events, not backend detections.',
              ),
              _TelemetryValue(
                label: 'Synchronization failures',
                value: '${health.synchronizationFailureCount}',
              ),
              if (health.rejectedReadings.isNotEmpty) ...[
                const Divider(height: 32),
                Text('Rejected readings', style: theme.textTheme.titleMedium),
                for (final reading in health.rejectedReadings)
                  _RejectedReadingTile(
                    controller: controller,
                    reading: reading,
                    gatewayId: health.gatewayId,
                    canRetry: health.canRetryRejectedReadings,
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _RejectedReadingTile extends StatelessWidget {
  const _RejectedReadingTile({
    required this.controller,
    required this.reading,
    required this.gatewayId,
    required this.canRetry,
  });

  final MonitoringController controller;
  final SimulatorRejectedReadingResponse reading;
  final String? gatewayId;
  final bool canRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final retrying = controller.isRetryingRejectedReading(reading.eventUuid);
    final retryEligible =
        canRetry && gatewayId != null && reading.status == 'REJECTED';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Collar ${reading.collarId} · ${reading.reasonCode}'),
          SelectableText(
            reading.eventUuid,
            key: Key('monitoring.rejected.${reading.eventUuid}'),
            style: theme.textTheme.bodySmall,
          ),
          Text('Status: ${reading.status}'),
          if (reading.status == 'RETRY_REQUESTED')
            const Text(
              'Retry requested; waiting for the simulator to check in.',
            ),
          if (retryEligible)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: Key('monitoring.retry.${reading.eventUuid}'),
                onPressed: retrying ? null : () => _requestRetry(context),
                icon: retrying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: const Text('Request retry'),
              ),
            ),
          const Divider(),
        ],
      ),
    );
  }

  Future<void> _requestRetry(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request reading retry?'),
        content: const Text(
          'The software simulated gateway will retry this stored reading when it next checks in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Request retry'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await controller.retryRejectedReading(
        gatewayId: gatewayId!,
        collarId: reading.collarId,
        eventUuid: reading.eventUuid,
      );
    } on MonitoringApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }
}

class _TelemetryHistoryPanel extends StatelessWidget {
  const _TelemetryHistoryPanel({required this.controller});

  final MonitoringController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = controller.historyResponse;
    return Card(
      key: const Key('monitoring.history.panel'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Telemetry history', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Choose a measurement-time range to review saved readings.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(
              '${_formatTimestamp(controller.historyFrom)} — '
              '${_formatTimestamp(controller.historyTo)}',
              key: const Key('monitoring.history.range'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('monitoring.history.chooseRange'),
                  onPressed: controller.isLoadingHistory
                      ? null
                      : () => unawaited(_chooseRange(context)),
                  icon: const Icon(Icons.date_range_outlined),
                  label: const Text('Select date and time range'),
                ),
                FilledButton.tonalIcon(
                  key: const Key('monitoring.history.load'),
                  onPressed: controller.isLoadingHistory
                      ? null
                      : () => unawaited(controller.loadHistory()),
                  icon: const Icon(Icons.history),
                  label: const Text('Load history'),
                ),
              ],
            ),
            if (controller.isLoadingHistory) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(
                key: Key('monitoring.loading.history'),
              ),
              const SizedBox(height: 8),
              const Text('Loading historical readings…'),
            ] else if (controller.historyFailure case final failure?) ...[
              const SizedBox(height: 16),
              _FailurePanel(
                key: const Key('monitoring.error.history'),
                failure: failure,
                onRetry: () => unawaited(controller.retryHistory()),
              ),
            ] else if (controller.hasLoadedHistory &&
                (history == null || history.content.isEmpty)) ...[
              const SizedBox(height: 16),
              const _InformationPanel(
                key: Key('monitoring.history.empty'),
                icon: Icons.search_off_outlined,
                title: 'No readings in this range',
                message: 'The backend returned no telemetry readings for the selected measurement-time range.',
              ),
            ] else if (history != null) ...[
              const SizedBox(height: 8),
              Text(
                '${history.totalElements} saved readings · '
                'page ${history.page + 1} of ${history.totalPages}',
                key: const Key('monitoring.history.summary'),
                style: theme.textTheme.bodySmall,
              ),
              TelemetryHistoryChart(
                key: const Key('monitoring.history.temperature'),
                title: 'Temperature',
                unit: '°C',
                readings: history.content,
                valueForReading: (reading) => reading.temperatureC,
              ),
              TelemetryHistoryChart(
                key: const Key('monitoring.history.activity'),
                title: 'Activity',
                unit: '%',
                readings: history.content,
                valueForReading: (reading) => reading.activityPercent,
              ),
              TelemetryHistoryChart(
                key: const Key('monitoring.history.battery'),
                title: 'Battery',
                unit: '%',
                readings: history.content,
                valueForReading: (reading) => reading.batteryPercent,
              ),
              TelemetryHistoryChart(
                key: const Key('monitoring.history.loraRssi'),
                title: 'LoRa signal strength',
                unit: 'dBm',
                readings: history.content,
                valueForReading: (reading) => reading.loraRssiDbm?.toDouble(),
              ),
              TelemetryHistoryChart(
                key: const Key('monitoring.history.gpsLatitude'),
                title: 'GPS latitude',
                unit: '°',
                readings: history.content,
                valueForReading: (reading) => reading.gpsLatitude,
              ),
              TelemetryHistoryChart(
                key: const Key('monitoring.history.gpsLongitude'),
                title: 'GPS longitude',
                unit: '°',
                readings: history.content,
                valueForReading: (reading) => reading.gpsLongitude,
              ),
              const SizedBox(height: 8),
              Text('Readings', style: theme.textTheme.titleMedium),
              ...history.content.map(_HistoryReadingTile.new),
              if (history.totalPages > 1)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      key: const Key('monitoring.history.previous'),
                      onPressed: history.first || controller.isLoadingHistory
                          ? null
                          : () => unawaited(
                              controller.loadHistoryPage(history.page - 1),
                            ),
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                    TextButton.icon(
                      key: const Key('monitoring.history.next'),
                      onPressed: history.last || controller.isLoadingHistory
                          ? null
                          : () => unawaited(
                              controller.loadHistoryPage(history.page + 1),
                            ),
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),
            ] else ...[
              const SizedBox(height: 12),
              const Text('Load a range to view historical readings.'),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _chooseRange(BuildContext context) async {
    final now = DateTime.now();
    final start = controller.historyFrom.toLocal();
    final end = controller.historyTo.toLocal();
    final selectedDates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: DateTime(start.year, start.month, start.day),
        end: DateTime(end.year, end.month, end.day),
      ),
    );
    if (selectedDates == null || !context.mounted) {
      return;
    }

    final startTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
      helpText: 'Select start time',
    );
    if (startTime == null || !context.mounted) {
      return;
    }
    final endTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(end),
      helpText: 'Select end time',
    );
    if (endTime == null || !context.mounted) {
      return;
    }

    final from = DateTime(
      selectedDates.start.year,
      selectedDates.start.month,
      selectedDates.start.day,
      startTime.hour,
      startTime.minute,
    );
    final to = DateTime(
      selectedDates.end.year,
      selectedDates.end.month,
      selectedDates.end.day,
      endTime.hour,
      endTime.minute,
    );
    if (from.isAfter(to)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Start time must be before end time.')),
      );
      return;
    }
    await controller.loadHistory(from: from, to: to);
  }
}

class _HistoryReadingTile extends StatelessWidget {
  const _HistoryReadingTile(this.reading);

  final TelemetryReadingResponse reading;

  @override
  Widget build(BuildContext context) {
    final values = <String>[
      if (reading.temperatureC != null)
        'Temperature ${_number(reading.temperatureC!)} °C',
      if (reading.activityPercent != null)
        'Activity ${_number(reading.activityPercent!)}%',
      if (reading.gpsLatitude != null && reading.gpsLongitude != null)
        'GPS ${_number(reading.gpsLatitude!)}, ${_number(reading.gpsLongitude!)}',
      if (reading.batteryPercent != null)
        'Battery ${_number(reading.batteryPercent!)}%',
      if (reading.loraRssiDbm != null) 'LoRa ${reading.loraRssiDbm} dBm',
    ];
    final details = <String>[
      if (reading.gpsFixStatus != null) 'GPS fix ${reading.gpsFixStatus}',
      if (reading.batteryCondition != null)
        'Battery condition ${reading.batteryCondition}',
      if (reading.loraCommunicationStatus != null)
        'LoRa status ${reading.loraCommunicationStatus}',
      if (reading.movementState != null) 'Movement ${reading.movementState}',
      if (reading.esp32Status != null) 'ESP32 ${reading.esp32Status}',
      'Data origin ${reading.dataOrigin}',
    ];
    return ListTile(
      key: Key('monitoring.history.reading.${reading.eventUuid}'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(_formatTimestamp(reading.measuredAt)),
      subtitle: Text(
        [
          'Animal at measurement: ${reading.animalAssignment == null ? 'No historical assignment recorded' : 'Animal ID ${reading.animalAssignment!.animalId}'}',
          values.isEmpty
              ? 'No numeric sensor values were reported.'
              : values.join(' · '),
          if (details.isNotEmpty) details.join(' · '),
        ].join('\n'),
      ),
    );
  }
}

class _ReadingAnimalAssignment extends StatelessWidget {
  const _ReadingAnimalAssignment({
    required this.reading,
    required this.animal,
    required this.currentAnimalId,
  });

  final TelemetryReadingResponse reading;
  final AnimalResponse? animal;
  final int? currentAnimalId;

  @override
  Widget build(BuildContext context) {
    final assignment = reading.animalAssignment;
    final label = assignment == null
        ? 'No historical animal assignment recorded'
        : animal == null
        ? 'Animal #${assignment.animalId}'
        : _animalLabel(animal!);
    final isDifferent =
        assignment != null &&
        currentAnimalId != null &&
        assignment.animalId != currentAnimalId;

    return Container(
      key: const Key('monitoring.telemetry.animalAssignment'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Animal assigned when measured: $label'),
          if (isDifferent) ...[
            const SizedBox(height: 4),
            const Text(
              'This historical assignment differs from the collar’s current assignment.',
            ),
          ],
        ],
      ),
    );
  }
}

class _TelemetryValue extends StatelessWidget {
  const _TelemetryValue({
    required this.label,
    required this.value,
    this.detail,
  });

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: Text(label, style: textTheme.labelLarge)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value),
                if (detail != null) Text(detail!, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StaleNotice extends StatelessWidget {
  const _StaleNotice({required this.staleAfter});

  final Duration staleAfter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const Key('monitoring.telemetry.stale'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        'Stale telemetry: this measurement is at least '
        '${_durationLabel(staleAfter)} old.',
        style: TextStyle(color: colors.onTertiaryContainer),
      ),
    );
  }
}

class _RecentNotice extends StatelessWidget {
  const _RecentNotice({required this.staleAfter});

  final Duration staleAfter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const Key('monitoring.telemetry.recent'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        'Recent telemetry: the measurement is less than '
        '${_durationLabel(staleAfter)} old.',
        style: TextStyle(color: colors.onPrimaryContainer),
      ),
    );
  }
}

class _LoadingPanel extends StatelessWidget {
  const _LoadingPanel({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(label),
          ],
        ),
      ),
    );
  }
}

class _InformationPanel extends StatelessWidget {
  const _InformationPanel({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(message),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FailurePanel extends StatelessWidget {
  const _FailurePanel({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final MonitoringFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = switch (failure.kind) {
      MonitoringFailureKind.unauthorized => 'Sign-in required',
      MonitoringFailureKind.forbidden => 'Access denied',
      MonitoringFailureKind.network => 'Network unavailable',
      MonitoringFailureKind.server => 'Service unavailable',
      MonitoringFailureKind.request => 'Monitoring request failed',
    };

    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              failure.message,
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('monitoring.failure.retry'),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _animalLabel(AnimalResponse animal) {
  final tag = animal.tagIdentifier;
  return tag == null || tag.trim().isEmpty
      ? '${animal.name} (animal #${animal.id})'
      : '${animal.name} (tag $tag)';
}

String _number(double value) => value.toString();

String _formatTimestamp(DateTime value) {
  final local = value.toLocal();
  final date =
      '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
  final time =
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}:'
      '${local.second.toString().padLeft(2, '0')}';
  return '$date $time ${local.timeZoneName}';
}

String _formatDate(DateTime value) {
  final date = value.toUtc();
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String _durationLabel(Duration duration) {
  if (duration.inMinutes < 1) {
    return '${duration.inSeconds} seconds';
  }
  if (duration.inHours >= 1) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return minutes == 0 ? '$hours hours' : '$hours hours $minutes minutes';
  }
  return '${duration.inMinutes} minutes';
}
