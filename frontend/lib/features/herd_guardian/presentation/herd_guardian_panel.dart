import 'dart:async';

import 'package:flutter/material.dart';

import '../../monitoring/application/monitoring_controller.dart';
import '../../monitoring/data/monitoring_models.dart';
import '../application/herd_guardian_controller.dart';
import '../data/herd_guardian_models.dart';

class HerdGuardianPanel extends StatefulWidget {
  const HerdGuardianPanel({
    required this.monitoringController,
    required this.controller,
    super.key,
  });

  final MonitoringController monitoringController;
  final HerdGuardianController controller;

  @override
  State<HerdGuardianPanel> createState() => _HerdGuardianPanelState();
}

class _HerdGuardianPanelState extends State<HerdGuardianPanel> {
  int? _observedFarmId;

  @override
  void initState() {
    super.initState();
    widget.monitoringController.addListener(_handleMonitoringChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _synchronizeFarmAndAnimal();
      }
    });
  }

  @override
  void didUpdateWidget(covariant HerdGuardianPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monitoringController != widget.monitoringController) {
      oldWidget.monitoringController.removeListener(_handleMonitoringChange);
      widget.monitoringController.addListener(_handleMonitoringChange);
      _observedFarmId = null;
      _synchronizeFarmAndAnimal();
    }
  }

  void _handleMonitoringChange() {
    _synchronizeFarmAndAnimal();
    if (mounted) {
      setState(() {});
    }
  }

  void _synchronizeFarmAndAnimal() {
    final selectedFarmId = widget.monitoringController.selectedFarm?.id;
    if (selectedFarmId == null) {
      return;
    }
    if (_observedFarmId != selectedFarmId) {
      _observedFarmId = selectedFarmId;
      unawaited(widget.controller.loadFarm(selectedFarmId));
    }
    final animals = widget.monitoringController.animals;
    if (animals.isNotEmpty &&
        widget.controller.selectedAnimalId != animals.first.id &&
        !animals.any(
          (animal) => animal.id == widget.controller.selectedAnimalId,
        )) {
      unawaited(widget.controller.selectAnimal(animals.first.id));
    } else if (animals.isNotEmpty &&
        widget.controller.selectedAnimalId == null) {
      unawaited(widget.controller.selectAnimal(animals.first.id));
    }
  }

  @override
  void dispose() {
    widget.monitoringController.removeListener(_handleMonitoringChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final animals = widget.monitoringController.animals;
        return Card(
          key: const Key('herdGuardian.panel'),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Herd Guardian',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      key: const Key('herdGuardian.refresh'),
                      tooltip: 'Refresh Herd Guardian data',
                      onPressed: controller.farmId == null
                          ? null
                          : () => unawaited(controller.refresh()),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const Text(
                  'Risk indicators support farmer review; they are not veterinary diagnoses.',
                ),
                const SizedBox(height: 16),
                if (animals.isEmpty)
                  const Text(
                    'Animal-specific baselines and detections are unavailable until this farm has animals.',
                    key: Key('herdGuardian.noAnimals'),
                  )
                else
                  _AnimalSelector(
                    animals: animals,
                    selectedAnimalId: controller.selectedAnimalId,
                    onChanged: (animalId) {
                      if (animalId != null) {
                        unawaited(controller.selectAnimal(animalId));
                      }
                    },
                  ),
                if (controller.isLoadingRole) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(
                    key: Key('herdGuardian.loading.role'),
                  ),
                ] else if (controller.roleFailure case final failure?) ...[
                  _FailureNotice(
                    key: const Key('herdGuardian.error.role'),
                    failure: failure,
                    onRetry: () => unawaited(controller.refresh()),
                  ),
                ] else if (controller.currentMember != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Farm role: ${controller.currentMember!.role}',
                    key: const Key('herdGuardian.memberRole'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 20),
                _BaselineSection(controller: controller),
                const SizedBox(height: 20),
                _DetectionsSection(controller: controller),
                const SizedBox(height: 20),
                _MlAssessmentHistorySection(
                  controller: controller,
                  animals: animals,
                ),
                const SizedBox(height: 20),
                _ActiveAlertsSection(
                  controller: controller,
                  onOpenAlert: (alert) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HerdGuardianAlertDetailScreen(
                        controller: controller,
                        alertId: alert.alertId,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _SmartResponseNotificationsSection(
                  controller: controller,
                  onOpenAlert: (alertId) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HerdGuardianAlertDetailScreen(
                        controller: controller,
                        alertId: alertId,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SmartResponseNotificationsSection extends StatelessWidget {
  const _SmartResponseNotificationsSection({
    required this.controller,
    required this.onOpenAlert,
  });

  final HerdGuardianController controller;
  final ValueChanged<int> onOpenAlert;

  @override
  Widget build(BuildContext context) {
    final page = controller.smartResponseNotifications;
    return Column(
      key: const Key('smartResponse.notifications'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SmartResponse notifications',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (controller.isLoadingSmartResponseNotifications)
          const LinearProgressIndicator(
            key: Key('smartResponse.loading.notifications'),
          )
        else if (controller.smartResponseNotificationsFailure
            case final failure?)
          _FailureNotice(
            key: const Key('smartResponse.error.notifications'),
            failure: failure,
            onRetry: () => unawaited(controller.refresh()),
          )
        else if (page == null || page.content.isEmpty)
          const Text(
            'No in-app response notifications are available.',
            key: Key('smartResponse.empty.notifications'),
          )
        else ...[
          ...page.content.map(
            (notification) => _SmartResponseNotificationTile(
              notification: notification,
              isMarkingRead: controller.isMarkingNotificationRead,
              onOpenAlert: onOpenAlert,
              onMarkRead:
                  notification.channel == 'IN_APP' &&
                      notification.readAt == null
                  ? () => unawaited(
                      controller.markSmartResponseNotificationRead(
                        notification.notificationId,
                      ),
                    )
                  : null,
            ),
          ),
          if (controller.notificationActionFailure case final failure?)
            _FailureNotice(
              key: const Key('smartResponse.error.markRead'),
              failure: failure,
            ),
          _PageControls(
            keyPrefix: 'smartResponse.notifications',
            page: page,
            isLoading: controller.isLoadingSmartResponseNotifications,
            onPrevious: () => unawaited(
              controller.loadSmartResponseNotificationPage(page.page - 1),
            ),
            onNext: () => unawaited(
              controller.loadSmartResponseNotificationPage(page.page + 1),
            ),
          ),
        ],
      ],
    );
  }
}

class _SmartResponseNotificationTile extends StatelessWidget {
  const _SmartResponseNotificationTile({
    required this.notification,
    required this.isMarkingRead,
    required this.onMarkRead,
    required this.onOpenAlert,
  });

  final SmartResponseNotificationResponse notification;
  final bool isMarkingRead;
  final VoidCallback? onMarkRead;
  final ValueChanged<int> onOpenAlert;

  @override
  Widget build(BuildContext context) {
    final isInApp = notification.channel == 'IN_APP';
    final confirmedAt = notification.confirmedDeliveredAt;
    final status = isInApp
        ? notification.readAt == null
              ? 'In-app notification · unread'
              : 'In-app notification · read ${_formatTimestamp(notification.readAt!)}'
        : confirmedAt == null
        ? '${notification.status} · delivery not confirmed'
        : 'Delivery confirmed ${_formatTimestamp(confirmedAt)}';
    return Card(
      key: Key('smartResponse.notification.${notification.notificationId}'),
      margin: const EdgeInsets.only(top: 6),
      child: ListTile(
        title: Text('Alert #${notification.alertId} · ${notification.channel}'),
        subtitle: Text(
          '$status\n'
          'Scheduled ${_formatTimestamp(notification.scheduledAt)} · '
          '${notification.attemptCount} attempt(s)',
        ),
        isThreeLine: true,
        trailing: onMarkRead == null
            ? null
            : TextButton(
                key: Key(
                  'smartResponse.notification.markRead.${notification.notificationId}',
                ),
                onPressed: isMarkingRead ? null : onMarkRead,
                child: const Text('Mark read'),
              ),
        onTap: () => onOpenAlert(notification.alertId),
      ),
    );
  }
}

class _AnimalSelector extends StatelessWidget {
  const _AnimalSelector({
    required this.animals,
    required this.selectedAnimalId,
    required this.onChanged,
  });

  final List<AnimalResponse> animals;
  final int? selectedAnimalId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Animal baseline and detections',
        border: OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          key: const Key('herdGuardian.animal.selector'),
          isExpanded: true,
          value: animals.any((animal) => animal.id == selectedAnimalId)
              ? selectedAnimalId
              : null,
          hint: const Text('Select an animal'),
          items: animals
              .map(
                (animal) => DropdownMenuItem<int>(
                  value: animal.id,
                  child: Text('${animal.name} · #${animal.id}'),
                ),
              )
              .toList(growable: false),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _BaselineSection extends StatelessWidget {
  const _BaselineSection({required this.controller});

  final HerdGuardianController controller;

  @override
  Widget build(BuildContext context) {
    final baseline = controller.baseline;
    return Column(
      key: const Key('herdGuardian.baseline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Individual baseline',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (controller.isLoadingBaseline)
          const LinearProgressIndicator(
            key: Key('herdGuardian.loading.baseline'),
          )
        else if (controller.baselineFailure case final failure?)
          _FailureNotice(
            key: const Key('herdGuardian.error.baseline'),
            failure: failure,
            onRetry: () => unawaited(controller.loadBaseline()),
          )
        else if (controller.selectedAnimalId == null)
          const Text('Select an animal to view its baseline.')
        else if (baseline == null)
          const Text(
            'No baseline is available for this animal yet.',
            key: Key('herdGuardian.empty.baseline'),
          )
        else ...[
          Text(
            'Status: ${baseline.status} · Animal #${baseline.animalId}',
            key: const Key('herdGuardian.baseline.status'),
          ),
          Text(
            baseline.latestMeasurementAt == null
                ? 'Latest physical measurement: not available'
                : 'Latest physical measurement: ${_formatTimestamp(baseline.latestMeasurementAt!)}',
          ),
          Text(
            'Baseline window: ${_formatTimestamp(baseline.windowStart)} — ${_formatTimestamp(baseline.windowEnd)}',
          ),
          const Text(
            'Confidence reflects sample count only; it is not a diagnosis.',
            key: Key('herdGuardian.baseline.confidenceNotice'),
          ),
          if (baseline.status != 'READY')
            const Text(
              'Coverage is incomplete. Do not treat this baseline as reliable for every metric.',
              key: Key('herdGuardian.baseline.limited'),
            ),
          if (baseline.metrics.isEmpty)
            const Text('No baseline metrics were returned.')
          else
            ...baseline.metrics.map(_BaselineMetricTile.new),
        ],
      ],
    );
  }
}

class _BaselineMetricTile extends StatelessWidget {
  const _BaselineMetricTile(this.metric);

  final AnimalBaselineMetricResponse metric;

  @override
  Widget build(BuildContext context) {
    final expected =
        metric.expectedLowerBound != null || metric.expectedUpperBound != null
        ? '${_formatNumber(metric.expectedLowerBound)} – ${_formatNumber(metric.expectedUpperBound)} ${metric.unit}'
        : 'Not reported';
    final estimate = metric.median == null
        ? 'Not reported'
        : '${_formatNumber(metric.median)} ${metric.unit}';
    final dimension = [
      if (metric.utcHour != null) 'UTC hour ${metric.utcHour}',
      if (metric.categoryValue != null) metric.categoryValue!,
    ].join(' · ');
    return ListTile(
      key: Key('herdGuardian.baseline.metric.${metric.metric}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        '${metric.metric}${dimension.isEmpty ? '' : ' · $dimension'}',
      ),
      subtitle: Text(
        'Samples ${metric.sampleCount} · ${metric.confidence} confidence '
        '(${metric.confidenceBasis}) · Expected $expected · Median $estimate',
      ),
    );
  }
}

class _DetectionsSection extends StatelessWidget {
  const _DetectionsSection({required this.controller});

  final HerdGuardianController controller;

  @override
  Widget build(BuildContext context) {
    final page = controller.detections;
    return Column(
      key: const Key('herdGuardian.detections'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Detections', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (controller.isLoadingDetections)
          const LinearProgressIndicator(
            key: Key('herdGuardian.loading.detections'),
          )
        else if (controller.detectionsFailure case final failure?)
          _FailureNotice(
            key: const Key('herdGuardian.error.detections'),
            failure: failure,
            onRetry: () => unawaited(
              controller.loadDetections(
                animalId: controller.selectedAnimalId,
                page: controller.detectionPage,
              ),
            ),
          )
        else if (page == null || page.content.isEmpty)
          const Text(
            'No detections have been returned for this animal.',
            key: Key('herdGuardian.empty.detections'),
          )
        else ...[
          ...page.content.map(
            (detection) => _DetectionTile(detection, controller),
          ),
          _PageControls(
            keyPrefix: 'herdGuardian.detections',
            page: page,
            isLoading: controller.isLoadingDetections,
            onPrevious: () =>
                unawaited(controller.loadDetectionPage(page.page - 1)),
            onNext: () =>
                unawaited(controller.loadDetectionPage(page.page + 1)),
          ),
        ],
      ],
    );
  }
}

class _MlAssessmentHistorySection extends StatelessWidget {
  const _MlAssessmentHistorySection({
    required this.controller,
    required this.animals,
  });

  final HerdGuardianController controller;
  final List<AnimalResponse> animals;

  @override
  Widget build(BuildContext context) {
    final page = controller.mlAssessmentHistory;
    final from = controller.mlAssessmentHistoryFrom;
    final to = controller.mlAssessmentHistoryTo;
    return Column(
      key: const Key('herdGuardian.mlAssessmentHistory'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'ML assessment history',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              key: const Key('herdGuardian.mlAssessmentHistory.refresh'),
              tooltip: 'Refresh ML assessment history',
              onPressed:
                  controller.farmId == null ||
                      controller.isLoadingMlAssessmentHistory
                  ? null
                  : () => unawaited(
                      controller.loadMlAssessmentHistory(
                        page: controller.mlAssessmentHistoryPage,
                      ),
                    ),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const Text(
          'Includes completed and unavailable assessments, whether or not a detection was created.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 220,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Animal',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    key: const Key(
                      'herdGuardian.mlAssessmentHistory.animalFilter',
                    ),
                    isExpanded: true,
                    value: controller.mlAssessmentHistoryAnimalId ?? 0,
                    items: [
                      const DropdownMenuItem<int>(
                        value: 0,
                        child: Text('All animals'),
                      ),
                      ...animals.map(
                        (animal) => DropdownMenuItem<int>(
                          value: animal.id,
                          child: Text('${animal.name} · #${animal.id}'),
                        ),
                      ),
                    ],
                    onChanged: (animalId) => unawaited(
                      controller.updateMlAssessmentHistoryFilters(
                        animalId: animalId == 0 ? null : animalId,
                        status: controller.mlAssessmentHistoryStatus,
                        from: from,
                        to: to,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 240,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Assessment status',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const Key(
                      'herdGuardian.mlAssessmentHistory.statusFilter',
                    ),
                    isExpanded: true,
                    value: controller.mlAssessmentHistoryStatus ?? '',
                    items: [
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text('All statuses'),
                      ),
                      ..._assessmentStatuses.map(
                        (status) => DropdownMenuItem<String>(
                          value: status,
                          child: Text(_assessmentStatusLabel(status)),
                        ),
                      ),
                    ],
                    onChanged: (status) => unawaited(
                      controller.updateMlAssessmentHistoryFilters(
                        animalId: controller.mlAssessmentHistoryAnimalId,
                        status: status == null || status.isEmpty
                            ? null
                            : status,
                        from: from,
                        to: to,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('herdGuardian.mlAssessmentHistory.dateFilter'),
              onPressed: () async {
                final today = DateTime.now();
                final selected = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(today.year + 1),
                  initialDateRange: from == null || to == null
                      ? null
                      : DateTimeRange(
                          start: DateTime(from.year, from.month, from.day),
                          end: DateTime(to.year, to.month, to.day),
                        ),
                );
                if (selected == null) {
                  return;
                }
                final start = DateTime(
                  selected.start.year,
                  selected.start.month,
                  selected.start.day,
                );
                final end =
                    DateTime(
                          selected.end.year,
                          selected.end.month,
                          selected.end.day,
                        )
                        .add(const Duration(days: 1))
                        .subtract(const Duration(microseconds: 1));
                await controller.updateMlAssessmentHistoryFilters(
                  animalId: controller.mlAssessmentHistoryAnimalId,
                  status: controller.mlAssessmentHistoryStatus,
                  from: start,
                  to: end,
                );
              },
              icon: const Icon(Icons.date_range),
              label: Text(
                from == null || to == null
                    ? 'Measurement dates'
                    : '${from.toLocal().toString().substring(0, 10)} — '
                          '${to.toLocal().toString().substring(0, 10)}',
              ),
            ),
            if (from != null || to != null)
              TextButton(
                key: const Key('herdGuardian.mlAssessmentHistory.clearDates'),
                onPressed: () => unawaited(
                  controller.updateMlAssessmentHistoryFilters(
                    animalId: controller.mlAssessmentHistoryAnimalId,
                    status: controller.mlAssessmentHistoryStatus,
                    from: null,
                    to: null,
                  ),
                ),
                child: const Text('Clear dates'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (controller.isLoadingMlAssessmentHistory)
          const LinearProgressIndicator(
            key: Key('herdGuardian.loading.mlAssessmentHistory'),
          )
        else if (controller.mlAssessmentHistoryFailure case final failure?)
          _FailureNotice(
            key: const Key('herdGuardian.error.mlAssessmentHistory'),
            failure: failure,
            onRetry: () => unawaited(
              controller.loadMlAssessmentHistory(
                page: controller.mlAssessmentHistoryPage,
              ),
            ),
          )
        else if (page == null || page.content.isEmpty)
          const Text(
            'No ML assessments match these filters. This does not mean the animals are healthy or that assessments were completed.',
            key: Key('herdGuardian.empty.mlAssessmentHistory'),
          )
        else ...[
          ...page.content.map(
            (assessment) => Card(
              key: Key(
                'herdGuardian.mlAssessmentHistory.${assessment.assessmentId}',
              ),
              margin: const EdgeInsets.only(top: 6),
              child: ListTile(
                leading: const Icon(Icons.analytics_outlined),
                title: Text(
                  'Animal #${assessment.animalId} · '
                  '${_assessmentStatusLabel(assessment.status)}',
                ),
                subtitle: Text(
                  'Measured ${_formatTimestamp(assessment.measuredAt)} · '
                  '${_originLabel(assessment.dataOrigin)}\n'
                  '${assessment.anomalyScore == null ? 'No anomaly score' : 'Anomaly score (not a probability): ${_formatScore(assessment.anomalyScore!)}'}'
                  '${assessment.riskCategory == null ? '' : ' · ${_riskCategoryLabel(assessment.riskCategory!)}'}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HerdGuardianMlAssessmentDetailScreen(
                      assessment: assessment,
                    ),
                  ),
                ),
              ),
            ),
          ),
          _PageControls(
            keyPrefix: 'herdGuardian.mlAssessmentHistory',
            page: page,
            isLoading: controller.isLoadingMlAssessmentHistory,
            onPrevious: () => unawaited(
              controller.loadMlAssessmentHistoryPage(page.page - 1),
            ),
            onNext: () => unawaited(
              controller.loadMlAssessmentHistoryPage(page.page + 1),
            ),
          ),
        ],
      ],
    );
  }
}

class HerdGuardianMlAssessmentDetailScreen extends StatelessWidget {
  const HerdGuardianMlAssessmentDetailScreen({
    required this.assessment,
    super.key,
  });

  final HerdGuardianMlAssessmentResponse assessment;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('ML assessment · Animal #${assessment.animalId}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MlAssessmentPanel(
            readingId: assessment.readingId,
            assessment: assessment,
            hasLookup: true,
            isLoading: false,
            failure: null,
            onRetry: () {},
          ),
        ],
      ),
    );
  }
}

class _DetectionTile extends StatelessWidget {
  const _DetectionTile(this.detection, this.controller);

  final HerdGuardianDetectionResponse detection;
  final HerdGuardianController controller;

  @override
  Widget build(BuildContext context) {
    final isMachineLearning = detection.source == 'MACHINE_LEARNING';
    final expected = [
      if (detection.expectedLowerBound != null)
        _formatNumber(detection.expectedLowerBound),
      if (detection.expectedUpperBound != null)
        _formatNumber(detection.expectedUpperBound),
    ];
    final range = isMachineLearning
        ? 'Model score (not a probability)'
        : expected.isEmpty
        ? 'No expected range reported'
        : 'Expected ${expected.join(' – ')} ${detection.unit}';
    final assessment = controller.mlAssessmentFor(detection);
    final assessmentFailure =
        controller.mlAssessmentFailures[detection.readingId];
    return Card(
      key: Key('herdGuardian.detection.${detection.detectionId}'),
      margin: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: Text('${detection.category} · ${detection.severity}'),
            subtitle: Text(
              '${isMachineLearning ? 'Score' : 'Observed'} '
              '${detection.observedValue} ${detection.unit} · $range\n'
              '${detection.explanation}\n'
              'Measured ${_formatTimestamp(detection.measuredAt)} · '
              'Detected ${_formatTimestamp(detection.detectedAt)}'
              '${isMachineLearning ? ' · ML confidence is not calibrated' : ' · ${detection.confidence} confidence · ${detection.supportingSampleCount} supporting samples'}'
              '${detection.historical ? ' · Historical evidence' : ''}\n'
              'Detection source: ${_detectionSourceLabel(detection.source)}',
            ),
            isThreeLine: true,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _MlAssessmentPanel(
              readingId: detection.readingId,
              assessment: assessment,
              hasLookup: controller.mlAssessments.containsKey(
                detection.readingId,
              ),
              isLoading: controller.loadingMlAssessments.contains(
                detection.readingId,
              ),
              failure: assessmentFailure,
              onRetry: () => unawaited(
                controller.loadMlAssessment(detection.readingId, retry: true),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MlAssessmentPanel extends StatelessWidget {
  const _MlAssessmentPanel({
    required this.readingId,
    required this.assessment,
    required this.hasLookup,
    required this.isLoading,
    required this.failure,
    required this.onRetry,
  });

  final int readingId;
  final HerdGuardianMlAssessmentResponse? assessment;
  final bool hasLookup;
  final bool isLoading;
  final HerdGuardianFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (assessment == null) {
      if (isLoading) {
        return const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('Checking for a separate ML assessment…'),
          ],
        );
      }
      if (failure != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ML assessment details could not be loaded. This does not change the detection above.',
              key: Key('herdGuardian.mlAssessment.error.$readingId'),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry ML details'),
            ),
          ],
        );
      }
      if (hasLookup) {
        return Text(
          'No separate ML assessment was recorded for this reading. The detection above remains available.',
          key: Key('herdGuardian.mlAssessment.none.$readingId'),
        );
      }
      return const SizedBox.shrink();
    }

    final result = assessment!;
    return Column(
      key: Key('herdGuardian.mlAssessment.$readingId'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Machine-learning assessment · ${_assessmentStatusLabel(result.status)}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(_assessmentStatusMessage(result)),
        Text(switch (result.dataOrigin.toUpperCase()) {
          'PHYSICAL' => 'Data source: physical collar telemetry.',
          'SIMULATED' => 'Simulated demonstration data — this is not a physical-animal result.',
          _ => 'Data source was not reported.',
        }),
        Text(
          'Farm #${result.farmId} · Animal #${result.animalId} · '
          'Reading #${result.readingId}',
        ),
        if (result.collarId != null || result.assignmentId != null)
          Text(
            'Historical collar ${result.collarId == null ? 'not reported' : '#${result.collarId}'} · '
            'assignment ${result.assignmentId == null ? 'not reported' : '#${result.assignmentId}'}',
          ),
        if (result.failureCode != null)
          Text('Reason code: ${result.failureCode}'),
        if (result.anomalyScore != null)
          Text(
            'Anomaly score (not a probability): '
            '${_formatScore(result.anomalyScore!)}',
            key: Key('herdGuardian.mlAssessment.score.$readingId'),
          ),
        if (result.riskCategory != null)
          Text('Model finding: ${_riskCategoryLabel(result.riskCategory!)}'),
        Text(result.explanation),
        if (result.featureDeviations.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text('Feature comparisons'),
          ...result.featureDeviations.map(_FeatureDeviationTile.new),
        ],
        if (result.modelVersion != null)
          Text('Model version: ${result.modelVersion}'),
        if (result.trainingDataOrigin != null)
          Text('Training data: ${_originLabel(result.trainingDataOrigin!)}'),
        if (result.trainingDatasetVersion != null)
          Text('Training dataset: ${result.trainingDatasetVersion}'),
        if (result.trainingSampleCount != null)
          Text('Training readings: ${result.trainingSampleCount}'),
        if (result.modelTrainedAt != null)
          Text('Model trained: ${_formatTimestamp(result.modelTrainedAt!)}'),
        if (result.trainingPeriodStart != null ||
            result.trainingPeriodEnd != null)
          Text(
            'Training period: ${_formatOptionalTimestamp(result.trainingPeriodStart)}'
            ' — ${_formatOptionalTimestamp(result.trainingPeriodEnd)}',
          ),
        Text('Measured: ${_formatTimestamp(result.measuredAt)}'),
        Text('Assessment recorded: ${_formatTimestamp(result.assessedAt)}'),
        const Text(
          'An anomaly score is not a disease or predator-attack probability.',
        ),
      ],
    );
  }
}

class _FeatureDeviationTile extends StatelessWidget {
  const _FeatureDeviationTile(this.deviation);

  final HerdGuardianMlFeatureDeviation deviation;

  @override
  Widget build(BuildContext context) {
    final observed =
        deviation.missing == true || deviation.observedValue == null
        ? 'not recorded'
        : '${deviation.observedValue}${deviation.unit.isEmpty ? '' : ' ${deviation.unit}'}';
    final details = <String>[
      'Observed: $observed',
      if (deviation.trainingMedian != null)
        'Training median: ${_formatNumber(deviation.trainingMedian)}${deviation.unit.isEmpty ? '' : ' ${deviation.unit}'}',
      if (deviation.differenceFromMedian != null)
        'Difference from training median: ${_formatNumber(deviation.differenceFromMedian)}${deviation.unit.isEmpty ? '' : ' ${deviation.unit}'}',
      if (deviation.robustZScore != null)
        'Baseline deviation score: ${_formatNumber(deviation.robustZScore)}',
      if (deviation.unseenCategory == true)
        'This movement category was not present in the training data.',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${_featureLabel(deviation.feature)} · ${details.join(' · ')}',
      ),
    );
  }
}

class _ActiveAlertsSection extends StatelessWidget {
  const _ActiveAlertsSection({
    required this.controller,
    required this.onOpenAlert,
  });

  final HerdGuardianController controller;
  final ValueChanged<HerdGuardianAlertResponse> onOpenAlert;

  @override
  Widget build(BuildContext context) {
    final page = controller.activeAlerts;
    return Column(
      key: const Key('herdGuardian.activeAlerts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Active alerts', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (controller.isLoadingAlerts)
          const LinearProgressIndicator(key: Key('herdGuardian.loading.alerts'))
        else if (controller.alertsFailure case final failure?)
          _FailureNotice(
            key: const Key('herdGuardian.error.alerts'),
            failure: failure,
            onRetry: () => unawaited(
              controller.loadActiveAlerts(page: controller.alertPage),
            ),
          )
        else if (page == null || page.content.isEmpty)
          const Text(
            'There are no active alerts for this farm.',
            key: Key('herdGuardian.empty.alerts'),
          )
        else ...[
          ...page.content.map(
            (alert) => Card(
              key: Key('herdGuardian.alert.${alert.alertId}'),
              margin: const EdgeInsets.only(top: 6),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: Text(
                  'Alert #${alert.alertId} · ${alert.state} · ${alert.evidence.severity}',
                ),
                subtitle: Text(
                  'Animal #${alert.animalId} · ${alert.evidence.category}\n'
                  '${alert.evidence.explanation}\n'
                  'Detection source: ${_detectionSourceLabel(alert.evidence.source)}'
                  '${alert.evidence.mlAssessment == null ? '' : ' · ML ${_assessmentStatusLabel(alert.evidence.mlAssessment!.status)}'}\n'
                  'Created ${_formatTimestamp(alert.createdAt)} · '
                  '${alert.supportingDetectionCount} linked detection(s)',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpenAlert(alert),
              ),
            ),
          ),
          _PageControls(
            keyPrefix: 'herdGuardian.alerts',
            page: page,
            isLoading: controller.isLoadingAlerts,
            onPrevious: () =>
                unawaited(controller.loadAlertPage(page.page - 1)),
            onNext: () => unawaited(controller.loadAlertPage(page.page + 1)),
          ),
        ],
      ],
    );
  }
}

class HerdGuardianAlertDetailScreen extends StatefulWidget {
  const HerdGuardianAlertDetailScreen({
    required this.controller,
    required this.alertId,
    super.key,
  });

  final HerdGuardianController controller;
  final int alertId;

  @override
  State<HerdGuardianAlertDetailScreen> createState() =>
      _HerdGuardianAlertDetailScreenState();
}

class _HerdGuardianAlertDetailScreenState
    extends State<HerdGuardianAlertDetailScreen> {
  final _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.controller.loadAlertDetail(widget.alertId));
      }
    });
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Alert #${widget.alertId}')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) {
            final controller = widget.controller;
            final alert = controller.alertDetail;
            return ListView(
              key: const Key('herdGuardian.alertDetail'),
              padding: const EdgeInsets.all(24),
              children: [
                const Text(
                  'Herd Guardian alerts are risk indicators, not veterinary diagnoses.',
                ),
                const SizedBox(height: 16),
                if (controller.isLoadingAlertDetail)
                  const LinearProgressIndicator(
                    key: Key('herdGuardian.loading.alertDetail'),
                  )
                else if (controller.alertDetailFailure case final failure?)
                  _FailureNotice(
                    key: const Key('herdGuardian.error.alertDetail'),
                    failure: failure,
                    onRetry: () =>
                        unawaited(controller.loadAlertDetail(widget.alertId)),
                  )
                else if (alert != null) ...[
                  Text('Status: ${alert.state}'),
                  Text('Animal #${alert.animalId} · Farm #${alert.farmId}'),
                  if (alert.collarId != null) Text('Collar #${alert.collarId}'),
                  Text('Created ${_formatTimestamp(alert.createdAt)}'),
                  if (alert.acknowledgedAt != null)
                    Text(
                      'Acknowledged ${_formatTimestamp(alert.acknowledgedAt!)}',
                    ),
                  if (alert.resolvedAt != null)
                    Text('Resolved ${_formatTimestamp(alert.resolvedAt!)}'),
                  const SizedBox(height: 16),
                  Text(
                    'Primary evidence',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  _DetectionTile(alert.evidence, controller),
                  const SizedBox(height: 16),
                  Text(
                    'Linked detection evidence (${alert.supportingDetectionCount})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (controller.isLoadingEvidence)
                    const LinearProgressIndicator(
                      key: Key('herdGuardian.loading.evidence'),
                    )
                  else if (controller.evidenceFailure case final failure?)
                    _FailureNotice(
                      key: const Key('herdGuardian.error.evidence'),
                      failure: failure,
                      onRetry: () =>
                          unawaited(controller.loadAlertDetail(widget.alertId)),
                    )
                  else if (controller.alertEvidence?.content.isEmpty ?? true)
                    const Text('No linked evidence was returned.')
                  else ...[
                    ...controller.alertEvidence!.content.map(
                      (detection) => _DetectionTile(detection, controller),
                    ),
                    _PageControls(
                      keyPrefix: 'herdGuardian.evidence',
                      page: controller.alertEvidence!,
                      isLoading: controller.isLoadingEvidence,
                      onPrevious: () => unawaited(
                        controller.loadEvidencePage(
                          controller.alertEvidence!.page - 1,
                        ),
                      ),
                      onNext: () => unawaited(
                        controller.loadEvidencePage(
                          controller.alertEvidence!.page + 1,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Farmer response history',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (alert.responses.isEmpty)
                    const Text('No farmer response has been recorded.')
                  else
                    ...alert.responses.map(
                      (response) => ListTile(
                        key: Key(
                          'herdGuardian.response.${response.responseId}',
                        ),
                        contentPadding: EdgeInsets.zero,
                        title: Text(response.action),
                        subtitle: Text(
                          '${response.note ?? 'No note'} · ${_formatTimestamp(response.createdAt)}',
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Notification and delivery history',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (!controller.canRespondToAlerts)
                    const Text(
                      'Notification delivery history is restricted to farm responders.',
                      key: Key('smartResponse.history.readOnly'),
                    )
                  else if (controller.isLoadingNotificationHistory)
                    const LinearProgressIndicator(
                      key: Key('smartResponse.loading.history'),
                    )
                  else if (controller.notificationHistoryFailure
                      case final failure?)
                    _FailureNotice(
                      key: const Key('smartResponse.error.history'),
                      failure: failure,
                      onRetry: () =>
                          unawaited(controller.loadAlertDetail(widget.alertId)),
                    )
                  else if (controller.alertNotificationHistory == null ||
                      controller.alertNotificationHistory!.content.isEmpty)
                    const Text(
                      'No notification attempts have been recorded for this alert.',
                      key: Key('smartResponse.empty.history'),
                    )
                  else ...[
                    ...controller.alertNotificationHistory!.content.map(
                      _NotificationHistoryTile.new,
                    ),
                    _PageControls(
                      keyPrefix: 'smartResponse.history',
                      page: controller.alertNotificationHistory!,
                      isLoading: controller.isLoadingNotificationHistory,
                      onPrevious: () => unawaited(
                        controller.loadNotificationHistoryPage(
                          controller.alertNotificationHistory!.page - 1,
                        ),
                      ),
                      onNext: () => unawaited(
                        controller.loadNotificationHistoryPage(
                          controller.alertNotificationHistory!.page + 1,
                        ),
                      ),
                    ),
                  ],
                  if (controller.canRespondToAlerts &&
                      alert.state != 'RESOLVED') ...[
                    const SizedBox(height: 16),
                    TextField(
                      key: const Key('herdGuardian.action.note'),
                      controller: _noteController,
                      maxLength: 1000,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Optional response note',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (controller.actionFailure case final failure?)
                      _FailureNotice(
                        key: const Key('herdGuardian.error.action'),
                        failure: failure,
                      ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (alert.state == 'ACTIVE')
                          OutlinedButton.icon(
                            key: const Key('herdGuardian.alert.acknowledge'),
                            onPressed: controller.isActingOnAlert
                                ? null
                                : () => unawaited(_acknowledge()),
                            icon: const Icon(Icons.done),
                            label: const Text('Acknowledge'),
                          ),
                        FilledButton.icon(
                          key: const Key('herdGuardian.alert.resolve'),
                          onPressed: controller.isActingOnAlert
                              ? null
                              : () => unawaited(_confirmResolve()),
                          icon: const Icon(Icons.task_alt),
                          label: const Text('Resolve alert'),
                        ),
                      ],
                    ),
                    if (controller.isActingOnAlert)
                      const LinearProgressIndicator(
                        key: Key('herdGuardian.loading.action'),
                      ),
                  ] else if (!controller.canRespondToAlerts)
                    const Text(
                      'Your current farm role is read-only for alert actions.',
                      key: Key('herdGuardian.actions.readOnly'),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _acknowledge() async {
    final succeeded = await widget.controller.acknowledgeAlert(
      note: _noteController.text,
    );
    if (succeeded && mounted) {
      _noteController.clear();
    }
  }

  Future<void> _confirmResolve() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolve this alert?'),
        content: const Text(
          'The alert will remain in incident history after resolution.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('herdGuardian.alert.confirmResolve'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Resolve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final succeeded = await widget.controller.resolveAlert(
      note: _noteController.text,
    );
    if (succeeded && mounted) {
      _noteController.clear();
    }
  }
}

class _NotificationHistoryTile extends StatelessWidget {
  const _NotificationHistoryTile(this.notification);

  final SmartResponseNotificationResponse notification;

  @override
  Widget build(BuildContext context) {
    final confirmedAt = notification.confirmedDeliveredAt;
    final status = notification.channel == 'IN_APP'
        ? notification.readAt == null
              ? 'In-app notification · unread'
              : 'In-app notification · read ${_formatTimestamp(notification.readAt!)}'
        : confirmedAt == null
        ? '${notification.status} · provider delivery not confirmed'
        : 'Provider delivery confirmed ${_formatTimestamp(confirmedAt)}';
    return Card(
      key: Key('smartResponse.history.${notification.notificationId}'),
      margin: const EdgeInsets.only(top: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${notification.channel} · $status'),
            Text('Scheduled ${_formatTimestamp(notification.scheduledAt)}'),
            Text('${notification.attemptCount} recorded attempt(s)'),
            if (notification.attempts.isEmpty)
              const Text('No provider attempt has been recorded.')
            else
              ...notification.attempts.map(
                (attempt) => Text(
                  'Attempt ${attempt.attemptNumber}: ${attempt.outcome} · '
                  '${_formatTimestamp(attempt.startedAt)}'
                  '${attempt.completedAt == null ? '' : ' — ${_formatTimestamp(attempt.completedAt!)}'}'
                  '${attempt.resultCode == null ? '' : ' · ${attempt.resultCode}'}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PageControls extends StatelessWidget {
  const _PageControls({
    required this.keyPrefix,
    required this.page,
    required this.isLoading,
    required this.onPrevious,
    required this.onNext,
  });

  final String keyPrefix;
  final HerdGuardianPageResponse<Object?> page;
  final bool isLoading;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('Page ${page.page + 1} of ${page.totalPages}'),
        Row(
          children: [
            IconButton(
              key: Key('$keyPrefix.previous'),
              tooltip: 'Previous page',
              onPressed: page.first || isLoading ? null : onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              key: Key('$keyPrefix.next'),
              tooltip: 'Next page',
              onPressed: page.last || isLoading ? null : onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}

class _FailureNotice extends StatelessWidget {
  const _FailureNotice({required this.failure, this.onRetry, super.key});

  final HerdGuardianFailure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final title = switch (failure.kind) {
      HerdGuardianFailureKind.unauthorized => 'Sign-in required',
      HerdGuardianFailureKind.forbidden => 'Access denied',
      HerdGuardianFailureKind.network => 'Network unavailable',
      HerdGuardianFailureKind.server => 'Service unavailable',
      HerdGuardianFailureKind.request => 'Request could not be completed',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                Text(failure.message),
                if (onRetry != null)
                  TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _assessmentStatuses = [
  'COMPLETED',
  'INSUFFICIENT_HISTORY',
  'MODEL_NOT_READY',
  'MODEL_STALE',
  'SERVICE_UNAVAILABLE',
  'INVALID_RESPONSE',
];

String _formatTimestamp(DateTime value) => value.toLocal().toString();

String _formatNumber(double? value) =>
    value == null ? 'not reported' : value.toStringAsPrecision(5);

String _formatOptionalTimestamp(DateTime? value) =>
    value == null ? 'not reported' : _formatTimestamp(value);

String _formatScore(double value) => value.toStringAsPrecision(5);

String _detectionSourceLabel(String source) => switch (source) {
  'MACHINE_LEARNING' => 'Machine learning',
  'RULE_BASED' => 'Statistical/rule-based monitoring',
  _ => source,
};

String _assessmentStatusLabel(String status) => switch (status) {
  'COMPLETED' => 'completed',
  'INSUFFICIENT_HISTORY' => 'not ready · more history needed',
  'MODEL_NOT_READY' => 'not ready · no suitable model',
  'MODEL_STALE' => 'not used · model data is stale',
  'SERVICE_UNAVAILABLE' => 'unavailable · service could not respond',
  'INVALID_RESPONSE' => 'unavailable · result could not be verified',
  _ => 'status: $status',
};

String _assessmentStatusMessage(HerdGuardianMlAssessmentResponse assessment) =>
    switch (assessment.status) {
      'COMPLETED' when assessment.riskCategory == 'ANOMALOUS_PATTERN' => 'The model flagged a pattern for review. This is not a veterinary diagnosis.',
      'COMPLETED' when assessment.riskCategory == 'NO_ANOMALY_FLAG' => 'The model did not flag an unusual pattern in this reading; this does not confirm the animal is healthy.',
      'COMPLETED' =>
        'The assessment completed. Use it alongside the other evidence shown.',
      'INSUFFICIENT_HISTORY' => 'There was not enough eligible animal history for a model result. No anomaly score was produced.',
      'MODEL_NOT_READY' => 'A suitable trained model was not ready. Existing statistical detections remain separate.',
      'MODEL_STALE' =>
        'The model or its training data was too old to use for a finding.',
      'SERVICE_UNAVAILABLE' => 'The ML service could not respond. Existing statistical monitoring continues independently.',
      'INVALID_RESPONSE' => 'The returned result could not be verified and was not used as an ML finding.',
      _ => 'The backend returned an assessment status that this app does not recognize.',
    };

String _riskCategoryLabel(String category) => switch (category) {
  'ANOMALOUS_PATTERN' => 'Unusual pattern flagged for review',
  'NO_ANOMALY_FLAG' => 'No unusual pattern flagged in this reading',
  _ => category,
};

String _originLabel(String origin) => switch (origin.toUpperCase()) {
  'PHYSICAL' => 'physical telemetry',
  'SIMULATED' => 'simulated demonstration data',
  _ => origin,
};

String _featureLabel(String feature) => switch (feature) {
  'activityPercent' => 'Activity',
  'temperatureC' => 'Temperature',
  'gpsDisplacement' => 'GPS movement',
  'movementState' => 'Movement state',
  _ => feature,
};
