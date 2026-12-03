import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/smart_insights_controller.dart';
import '../data/smart_insights_models.dart';
import 'smart_insights_csv_download.dart';

class SmartInsightsDashboardScreen extends StatefulWidget {
  const SmartInsightsDashboardScreen({required this.controller, super.key});

  final SmartInsightsController controller;

  @override
  State<SmartInsightsDashboardScreen> createState() =>
      _SmartInsightsDashboardScreenState();
}

class _SmartInsightsDashboardScreenState
    extends State<SmartInsightsDashboardScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.loadFarms());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SmartInsights'),
        actions: [
          IconButton(
            key: const Key('smartInsights.refresh'),
            tooltip: 'Refresh insights',
            onPressed: widget.controller.isLoading
                ? null
                : () => unawaited(widget.controller.refresh()),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            key: const Key('smartInsights.export'),
            tooltip: 'Export CSV report',
            onPressed:
                widget.controller.isExporting ||
                    widget.controller.selectedFarm == null
                ? null
                : _exportCsv,
            icon: widget.controller.isExporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
          ),
          const SizedBox(width: 8),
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
    if (controller.isLoadingFarms && controller.farms.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          key: Key('smartInsights.loadingFarms'),
        ),
      );
    }

    if (controller.farmsFailure != null && controller.farms.isEmpty) {
      return _CenteredFailure(
        failure: controller.farmsFailure!,
        onRetry: () => unawaited(controller.loadFarms()),
      );
    }

    if (controller.farms.isEmpty) {
      return const _CenteredEmpty(
        icon: Icons.agriculture_outlined,
        title: 'No farms available',
        message: 'A farm must be available to view analytics and reports.',
      );
    }

    if (controller.isLoading && controller.response == null) {
      return const Center(
        child: CircularProgressIndicator(key: Key('smartInsights.loading')),
      );
    }

    if (controller.failure != null && controller.response == null) {
      return _CenteredFailure(
        failure: controller.failure!,
        onRetry: () => unawaited(controller.refresh()),
      );
    }

    return RefreshIndicator(
      key: const Key('smartInsights.pullToRefresh'),
      onRefresh: controller.refresh,
      child: ListView(
        key: const Key('smartInsights.dashboard'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _intro(context),
          const SizedBox(height: 16),
          _filters(context, controller),
          if (controller.isLoading) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          if (controller.failure != null) ...[
            const SizedBox(height: 12),
            _FailureBanner(
              failure: controller.failure!,
              onRetry: () => unawaited(controller.refresh()),
            ),
          ],
          if (controller.response case final response?) ...[
            const SizedBox(height: 20),
            _responseBody(context, response),
          ],
        ],
      ),
    );
  }

  Widget _intro(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Farm intelligence',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Explore persisted farm, device, monitoring and care records for a selected period.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _filters(BuildContext context, SmartInsightsController controller) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 900;
        final farmPicker = DropdownButtonFormField<int>(
          key: const Key('smartInsights.farmSelector'),
          initialValue: controller.selectedFarm?.id,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Farm',
            prefixIcon: Icon(Icons.agriculture_outlined),
          ),
          items: controller.farms
              .map(
                (farm) =>
                    DropdownMenuItem(value: farm.id, child: Text(farm.name)),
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
        final periodPicker = OutlinedButton.icon(
          key: const Key('smartInsights.periodFilter'),
          onPressed: controller.isLoading
              ? null
              : () => _selectPeriod(context, controller),
          icon: const Icon(Icons.date_range_outlined),
          label: Text(
            '${_dateLabel(controller.from)} – ${_dateLabel(controller.to)}',
          ),
        );
        final originPicker = DropdownButtonFormField<String>(
          key: const Key('smartInsights.originFilter'),
          isExpanded: true,
          initialValue: controller.dataOrigin,
          decoration: const InputDecoration(
            labelText: 'Data origin',
            prefixIcon: Icon(Icons.hub_outlined),
          ),
          items: const [
            DropdownMenuItem(
              value: 'ALL',
              child: Text('All origins (separate)'),
            ),
            DropdownMenuItem(value: 'PHYSICAL', child: Text('Physical only')),
            DropdownMenuItem(value: 'SIMULATED', child: Text('Simulated only')),
          ],
          onChanged: controller.isLoading
              ? null
              : (value) {
                  if (value != null) {
                    unawaited(controller.setDataOrigin(value));
                  }
                },
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              farmPicker,
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerLeft, child: periodPicker),
              const SizedBox(height: 10),
              originPicker,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: farmPicker),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: periodPicker,
            ),
            const SizedBox(width: 12),
            Expanded(child: originPicker),
          ],
        );
      },
    );
  }

  Widget _responseBody(BuildContext context, SmartInsightsResponse response) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _reportHeading(context, response),
        const SizedBox(height: 16),
        _summaryMetrics(context, response),
        const SizedBox(height: 24),
        _sectionTitle(context, 'Herd overview', Icons.pets_outlined),
        _animalDistribution(context, response),
        const SizedBox(height: 24),
        _sectionTitle(context, 'Collars and telemetry', Icons.sensors_outlined),
        _coverageCards(context, response.collarCoverage),
        const SizedBox(height: 12),
        _telemetrySummaries(context, response.telemetry),
        const SizedBox(height: 12),
        _TrendCard(
          title: 'Activity trend',
          unit: '%',
          points: response.telemetryTrend,
          value: (point) => point.averageActivityPercent,
          count: (point) => point.activityValueCount,
          emptyMessage: 'No activity readings in this reporting period.',
        ),
        const SizedBox(height: 12),
        _TrendCard(
          title: 'Temperature trend',
          unit: '°C',
          points: response.telemetryTrend,
          value: (point) => point.averageTemperatureC,
          count: (point) => point.temperatureValueCount,
          emptyMessage: 'No temperature readings in this reporting period.',
        ),
        const SizedBox(height: 24),
        _sectionTitle(context, 'Herd Guardian', Icons.shield_outlined),
        _groupedCountCards<SmartInsightsDetectionSummary>(
          context,
          title: 'Detections by category and severity',
          rows: response.detections,
          origin: (row) => row.dataOrigin,
          label: (row) => '${row.category} · ${row.severity}',
          count: (row) => row.detectionCount,
          emptyMessage: 'No detection records in this reporting period.',
        ),
        const SizedBox(height: 12),
        _groupedCountCards<SmartInsightsAlertSummary>(
          context,
          title: 'Alerts by state and severity',
          rows: response.alerts,
          origin: (row) => row.dataOrigin,
          label: (row) => '${row.state} · ${row.severity}',
          count: (row) => row.alertCount,
          emptyMessage: 'No alert records in this reporting period.',
        ),
        const SizedBox(height: 24),
        _sectionTitle(
          context,
          'ML assessment summaries',
          Icons.insights_outlined,
        ),
        _mlSummaries(context, response.mlAssessments),
        const SizedBox(height: 12),
        _MlTrendCard(points: response.mlScoreTrend),
        const SizedBox(height: 24),
        _sectionTitle(context, 'SmartCare', Icons.health_and_safety_outlined),
        _careSummary(context, response.smartCare),
        const SizedBox(height: 24),
        _sectionTitle(
          context,
          'SmartResponse',
          Icons.notifications_active_outlined,
        ),
        _groupedCountCards<SmartInsightsIncidentSummary>(
          context,
          title: 'Response-linked incidents',
          rows: response.smartResponseIncidents,
          origin: (row) => row.dataOrigin,
          label: (row) => '${row.state} · ${row.severity}',
          count: (row) => row.incidentCount,
          emptyMessage:
              'No response-linked incidents in this reporting period.',
        ),
        const SizedBox(height: 12),
        _groupedCountCards<SmartInsightsNotificationSummary>(
          context,
          title: 'Notifications by channel and status',
          rows: response.smartResponse,
          origin: (row) => row.dataOrigin,
          label: (row) => '${row.channel} · ${row.status}',
          count: (row) => row.notificationCount,
          emptyMessage: 'No notification records in this reporting period.',
        ),
        const SizedBox(height: 24),
        _sectionTitle(
          context,
          'Period comparison',
          Icons.compare_arrows_outlined,
        ),
        _comparison(context, response),
        const SizedBox(height: 24),
        _limitations(context, response.limitations),
        const SizedBox(height: 8),
        Text(
          'Generated ${_dateTimeLabel(response.generatedAt)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _reportHeading(BuildContext context, SmartInsightsResponse response) {
    return Card(
      key: const Key('smartInsights.reportHeading'),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.analytics_outlined)),
        title: Text(response.farmName),
        subtitle: Text(
          '${_dateLabel(response.from)} – ${_dateLabel(response.to)}'
          ' · Origin filter: ${_originLabel(response.requestedDataOrigin)}',
        ),
        trailing: IconButton(
          tooltip: 'Export this report as CSV',
          onPressed: widget.controller.isExporting ? null : _exportCsv,
          icon: const Icon(Icons.download_outlined),
        ),
      ),
    );
  }

  Widget _summaryMetrics(BuildContext context, SmartInsightsResponse response) {
    final items = <_Metric>[
      _Metric('Animals', '${response.totalAnimals}', Icons.pets_outlined),
      _Metric(
        'Health profiles',
        '${response.smartCare.healthProfileCount}',
        Icons.assignment_ind_outlined,
      ),
      _Metric(
        'Overdue vaccinations',
        '${response.smartCare.overdueVaccinationsAsOfPeriodEnd}',
        Icons.event_busy_outlined,
        emphasize: response.smartCare.overdueVaccinationsAsOfPeriodEnd > 0,
      ),
      _Metric(
        'Overdue reminders',
        '${response.smartCare.overdueRemindersAsOfPeriodEnd}',
        Icons.notifications_paused_outlined,
        emphasize: response.smartCare.overdueRemindersAsOfPeriodEnd > 0,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 560
            ? 2
            : 1;
        return GridView.builder(
          key: const Key('smartInsights.summaryMetrics'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 118,
          ),
          itemBuilder: (context, index) => _MetricCard(metric: items[index]),
        );
      },
    );
  }

  Widget _animalDistribution(
    BuildContext context,
    SmartInsightsResponse response,
  ) {
    if (response.animalDistribution.isEmpty) {
      return const _EmptyCard(
        icon: Icons.pets_outlined,
        title: 'No animal distribution',
        message: 'There are no animal records to summarize for this farm.',
      );
    }
    return Card(
      child: Column(
        children: response.animalDistribution
            .map(
              (row) => ListTile(
                leading: const Icon(Icons.pets_outlined),
                title: Text(_humanize(row.species)),
                trailing: Text(
                  '${row.animalCount}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _coverageCards(
    BuildContext context,
    List<SmartInsightsCollarCoverage> coverage,
  ) {
    if (coverage.isEmpty) {
      return const _EmptyCard(
        icon: Icons.sensors_off_outlined,
        title: 'No collar inventory',
        message: 'No collar coverage records are available.',
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: coverage
          .map(
            (item) => SizedBox(
              width: 360,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _originLabel(item.dataOrigin),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _KeyValue('Total collars', '${item.totalCollars}'),
                      _KeyValue('Active', '${item.activeCollars}'),
                      _KeyValue('Assigned', '${item.assignedCollars}'),
                      _KeyValue('Fresh data', '${item.freshCollars}'),
                      _KeyValue(
                        'Without readings',
                        '${item.collarsWithoutReadings}',
                      ),
                      _KeyValue(
                        'Low/critical battery',
                        '${item.lowOrCriticalBatteryCollars}',
                      ),
                      _KeyValue(
                        'Average latest battery',
                        _percent(item.averageLatestBatteryPercent),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Current inventory snapshot; not historical battery state.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _telemetrySummaries(
    BuildContext context,
    List<SmartInsightsTelemetrySummary> summaries,
  ) {
    if (summaries.isEmpty) {
      return const _EmptyCard(
        icon: Icons.sensors_off_outlined,
        title: 'No telemetry',
        message: 'No telemetry summaries exist for this reporting period.',
      );
    }
    return Column(
      children: summaries
          .map(
            (item) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_originLabel(item.dataOrigin)} telemetry',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 20,
                      runSpacing: 10,
                      children: [
                        _InlineMetric('Readings', '${item.readingCount}'),
                        _InlineMetric(
                          'Animals with readings',
                          '${item.animalsWithReadings}',
                        ),
                        _InlineMetric(
                          'Animals without readings',
                          '${item.animalsWithoutReadings}',
                        ),
                        _InlineMetric(
                          'Average activity',
                          _percent(item.averageActivityPercent),
                        ),
                        _InlineMetric(
                          'Average temperature',
                          _temperature(item.averageTemperatureC),
                        ),
                        _InlineMetric(
                          'Average battery',
                          _percent(item.averageBatteryPercent),
                        ),
                        _InlineMetric(
                          'Last measured',
                          _dateTimeLabel(item.latestMeasuredAt),
                        ),
                        _InlineMetric(
                          'Last received',
                          _dateTimeLabel(item.latestReceivedAt),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _mlSummaries(BuildContext context, List<SmartInsightsMlSummary> rows) {
    if (rows.isEmpty) {
      return const _EmptyCard(
        icon: Icons.insights_outlined,
        title: 'No assessments',
        message: 'No machine-learning assessment records were found.',
      );
    }
    return Column(
      children: rows
          .map(
            (row) => Card(
              child: ListTile(
                leading: const Icon(Icons.analytics_outlined),
                title: Text(
                  '${_originLabel(row.dataOrigin)} · ${_humanize(row.status)}',
                ),
                subtitle: Text(
                  '${row.scoredAssessmentCount} of ${row.assessmentCount} assessments have a score',
                ),
                trailing: Text(
                  'Avg score: ${_decimal(row.averageAnomalyScore)}',
                  textAlign: TextAlign.end,
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _careSummary(BuildContext context, SmartInsightsCareSummary care) {
    final metrics = <_Metric>[
      _Metric(
        'Health records',
        '${care.healthRecords.fold<int>(0, (sum, item) => sum + item.recordCount)}',
        Icons.medical_information_outlined,
      ),
      _Metric(
        'Vaccinations recorded',
        '${care.vaccinationRecordCount}',
        Icons.vaccines_outlined,
      ),
      _Metric(
        'Due in 30 days',
        '${care.vaccinationsDueWithin30DaysAfterPeriodEnd}',
        Icons.event_available_outlined,
      ),
      _Metric(
        'Active treatments',
        '${care.activeTreatmentsAsOfPeriodEnd}',
        Icons.medication_outlined,
      ),
      _Metric(
        'Veterinary visits',
        '${care.veterinaryVisitCount}',
        Icons.local_hospital_outlined,
      ),
      _Metric(
        'Pending reminders',
        '${care.pendingReminders}',
        Icons.notifications_outlined,
      ),
      _Metric(
        'Completed reminders',
        '${care.completedReminders}',
        Icons.task_alt_outlined,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 800
                ? 4
                : constraints.maxWidth > 520
                ? 2
                : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: metrics.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 100,
              ),
              itemBuilder: (context, index) =>
                  _MetricCard(metric: metrics[index]),
            );
          },
        ),
        const SizedBox(height: 12),
        _groupedCountCards<SmartInsightsProfileStatus>(
          context,
          title: 'Profile status',
          rows: care.profileStatuses,
          origin: (_) => 'USER_ENTERED',
          label: (row) => _humanize(row.status),
          count: (row) => row.animalCount,
          emptyMessage: 'No health profiles have been recorded.',
        ),
        const SizedBox(height: 12),
        _groupedCountCards<SmartInsightsHealthRecordCount>(
          context,
          title: 'Health records by type',
          rows: care.healthRecords,
          origin: (_) => 'USER_ENTERED',
          label: (row) => _humanize(row.recordType),
          count: (row) => row.recordCount,
          emptyMessage: 'No health record types were recorded.',
        ),
        const SizedBox(height: 8),
        Text(
          'SmartCare entries are user-entered records, not sensor-derived diagnoses.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _comparison(BuildContext context, SmartInsightsResponse response) {
    if (response.comparison.isEmpty) {
      return const _EmptyCard(
        icon: Icons.compare_arrows_outlined,
        title: 'No comparable activity',
        message: 'No current or previous period activity is available.',
      );
    }
    return Column(
      children: response.comparison
          .map(
            (row) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _originLabel(row.dataOrigin),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    _ComparisonLine(
                      label: 'Telemetry readings',
                      current: row.currentTelemetryReadings,
                      previous: row.previousTelemetryReadings,
                    ),
                    _ComparisonLine(
                      label: 'Detections',
                      current: row.currentDetections,
                      previous: row.previousDetections,
                    ),
                    _ComparisonLine(
                      label: 'Alerts',
                      current: row.currentAlerts,
                      previous: row.previousAlerts,
                    ),
                    _ComparisonLine(
                      label: 'ML assessments',
                      current: row.currentMlAssessments,
                      previous: row.previousMlAssessments,
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _limitations(BuildContext context, List<String> limitations) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Data notes and limitations',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (limitations.isEmpty)
              const Text('No additional limitations were reported.')
            else
              ...limitations.map(
                (note) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 5, right: 8),
                        child: Icon(Icons.info_outline, size: 16),
                      ),
                      Expanded(child: Text(note)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 22),
            const SizedBox(width: 8),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      );

  Widget _groupedCountCards<T>(
    BuildContext context, {
    required String title,
    required List<T> rows,
    required String Function(T) origin,
    required String Function(T) label,
    required int Function(T) count,
    required String emptyMessage,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              Text(emptyMessage, style: Theme.of(context).textTheme.bodyMedium)
            else
              ...rows.map(
                (row) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_originLabel(origin(row))} · ${label(row)}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${count(row)}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectPeriod(
    BuildContext context,
    SmartInsightsController controller,
  ) async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: controller.from,
        end: controller.to,
      ),
      helpText: 'Select reporting period',
    );
    if (selected == null || !mounted) {
      return;
    }
    try {
      await controller.setPeriod(selected.start, selected.end);
    } on ArgumentError {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a period of 366 days or less.')),
      );
    }
  }

  Future<void> _exportCsv() async {
    final controller = widget.controller;
    final csv = await controller.exportCsv();
    if (!mounted || csv == null) {
      return;
    }
    final farmName = controller.selectedFarm?.name ?? 'farm';
    final safeFarmName = farmName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final filename =
        'smart-insights-${safeFarmName.isEmpty ? 'farm' : safeFarmName}-'
        '${_compactDate(controller.from)}-${_compactDate(controller.to)}.csv';
    final downloaded = await downloadSmartInsightsCsv(csv, filename);
    if (!downloaded) {
      await Clipboard.setData(ClipboardData(text: csv));
    }
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          downloaded
              ? 'CSV report downloaded.'
              : 'CSV report copied to clipboard. Paste it into a file to save.',
        ),
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({
    required this.title,
    required this.unit,
    required this.points,
    required this.value,
    required this.count,
    required this.emptyMessage,
  });

  final String title;
  final String unit;
  final List<SmartInsightsTelemetryTrend> points;
  final double? Function(SmartInsightsTelemetryTrend) value;
  final int Function(SmartInsightsTelemetryTrend) count;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final available = points.where((point) => value(point) != null).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (available.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(emptyMessage),
              )
            else ...[
              _OriginLegend(
                origins: available.map((point) => point.dataOrigin).toSet(),
              ),
              const SizedBox(height: 12),
              Semantics(
                label:
                    '$title chart from ${_dateLabel(available.first.date)} '
                    'to ${_dateLabel(available.last.date)}',
                child: SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: CustomPaint(
                    key: Key('smartInsights.chart.$title'),
                    painter: _TrendPainter(
                      points: available,
                      value: value,
                      primary: Theme.of(context).colorScheme.primary,
                      secondary: Theme.of(context).colorScheme.tertiary,
                      labelColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              _DateAxis(first: available.first.date, last: available.last.date),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _telemetrySeriesSummaries(
                  available,
                  value: value,
                  count: count,
                  unit: unit,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MlTrendCard extends StatelessWidget {
  const _MlTrendCard({required this.points});

  final List<SmartInsightsMlScoreTrend> points;

  @override
  Widget build(BuildContext context) {
    final available = points
        .where((point) => point.averageAnomalyScore != null)
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Anomaly-score trend',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Scores are model outputs, not probabilities or veterinary diagnoses.',
            ),
            const SizedBox(height: 12),
            if (available.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No scored assessments in this reporting period.'),
              )
            else ...[
              _OriginLegend(
                origins: available.map((point) => point.dataOrigin).toSet(),
              ),
              const SizedBox(height: 12),
              Semantics(
                label:
                    'Anomaly-score chart from ${_dateLabel(available.first.date)} '
                    'to ${_dateLabel(available.last.date)}',
                child: SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: CustomPaint(
                    key: const Key('smartInsights.chart.anomalyScore'),
                    painter: _MlTrendPainter(
                      points: available,
                      primary: Theme.of(context).colorScheme.primary,
                      secondary: Theme.of(context).colorScheme.tertiary,
                      labelColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              _DateAxis(first: available.first.date, last: available.last.date),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _mlSeriesSummaries(available),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

List<Widget> _telemetrySeriesSummaries(
  List<SmartInsightsTelemetryTrend> points, {
  required double? Function(SmartInsightsTelemetryTrend) value,
  required int Function(SmartInsightsTelemetryTrend) count,
  required String unit,
}) {
  final origins = points.map((point) => point.dataOrigin).toSet().toList()
    ..sort();
  return origins
      .map((origin) {
        final series = points
            .where(
              (point) => point.dataOrigin == origin && value(point) != null,
            )
            .toList();
        final average =
            series.fold<double>(0, (sum, point) => sum + value(point)!) /
            series.length;
        final sampleCount = series.fold<int>(
          0,
          (sum, point) => sum + count(point),
        );
        return Chip(
          visualDensity: VisualDensity.compact,
          label: Text(
            '${_originLabel(origin)} · mean ${average.toStringAsFixed(2)}$unit '
            '· $sampleCount values',
          ),
        );
      })
      .toList(growable: false);
}

List<Widget> _mlSeriesSummaries(List<SmartInsightsMlScoreTrend> points) {
  final origins = points.map((point) => point.dataOrigin).toSet().toList()
    ..sort();
  return origins
      .map((origin) {
        final series = points
            .where(
              (point) =>
                  point.dataOrigin == origin &&
                  point.averageAnomalyScore != null,
            )
            .toList();
        final average =
            series.fold<double>(
              0,
              (sum, point) => sum + point.averageAnomalyScore!,
            ) /
            series.length;
        final assessmentCount = series.fold<int>(
          0,
          (sum, point) => sum + point.scoredAssessmentCount,
        );
        return Chip(
          visualDensity: VisualDensity.compact,
          label: Text(
            '${_originLabel(origin)} · mean score ${average.toStringAsFixed(2)} '
            '· $assessmentCount scored',
          ),
        );
      })
      .toList(growable: false);
}

class _DateAxis extends StatelessWidget {
  const _DateAxis({required this.first, required this.last});

  final DateTime first;
  final DateTime last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(38, 0, 12, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(_dateLabel(first)), Text(_dateLabel(last))],
    ),
  );
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.value,
    required this.primary,
    required this.secondary,
    required this.labelColor,
  });

  final List<SmartInsightsTelemetryTrend> points;
  final double? Function(SmartInsightsTelemetryTrend) value;
  final Color primary;
  final Color secondary;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = EdgeInsets.fromLTRB(38, 12, 12, 24);
    final bounds = Rect.fromLTRB(
      inset.left,
      inset.top,
      size.width - inset.right,
      size.height - inset.bottom,
    );
    final values = points.map(value).whereType<double>().toList();
    if (values.isEmpty || bounds.width <= 0 || bounds.height <= 0) {
      return;
    }
    var low = values.reduce((a, b) => a < b ? a : b);
    var high = values.reduce((a, b) => a > b ? a : b);
    if (low == high) {
      low = low - 1;
      high = high + 1;
    }
    final gridPaint = Paint()
      ..color = labelColor.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var index = 0; index <= 3; index++) {
      final y = bounds.top + bounds.height * index / 3;
      canvas.drawLine(
        Offset(bounds.left, y),
        Offset(bounds.right, y),
        gridPaint,
      );
    }

    final origins = points.map((point) => point.dataOrigin).toSet().toList()
      ..sort();
    for (var originIndex = 0; originIndex < origins.length; originIndex++) {
      final origin = origins[originIndex];
      final series =
          points.where((point) => point.dataOrigin == origin).toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      final line = Path();
      var hasPoint = false;
      for (var index = 0; index < series.length; index++) {
        final current = value(series[index]);
        if (current == null) {
          hasPoint = false;
          continue;
        }
        final x = series.length == 1
            ? bounds.center.dx
            : bounds.left + bounds.width * index / (series.length - 1);
        final y =
            bounds.bottom - ((current - low) / (high - low)) * bounds.height;
        if (!hasPoint) {
          line.moveTo(x, y);
          hasPoint = true;
        } else {
          line.lineTo(x, y);
        }
        canvas.drawCircle(
          Offset(x, y),
          3.5,
          Paint()..color = _seriesColor(originIndex, primary, secondary),
        );
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = _seriesColor(originIndex, primary, secondary)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    _drawEdgeLabels(canvas, size, low, high, labelColor);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.labelColor != labelColor;
}

class _MlTrendPainter extends CustomPainter {
  _MlTrendPainter({
    required this.points,
    required this.primary,
    required this.secondary,
    required this.labelColor,
  });

  final List<SmartInsightsMlScoreTrend> points;
  final Color primary;
  final Color secondary;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = EdgeInsets.fromLTRB(38, 12, 12, 24);
    final bounds = Rect.fromLTRB(
      inset.left,
      inset.top,
      size.width - inset.right,
      size.height - inset.bottom,
    );
    final values = points
        .map((point) => point.averageAnomalyScore)
        .whereType<double>()
        .toList();
    if (values.isEmpty || bounds.width <= 0 || bounds.height <= 0) {
      return;
    }
    var low = values.reduce((a, b) => a < b ? a : b);
    var high = values.reduce((a, b) => a > b ? a : b);
    if (low == high) {
      low = low - 1;
      high = high + 1;
    }
    final gridPaint = Paint()
      ..color = labelColor.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var index = 0; index <= 3; index++) {
      final y = bounds.top + bounds.height * index / 3;
      canvas.drawLine(
        Offset(bounds.left, y),
        Offset(bounds.right, y),
        gridPaint,
      );
    }
    final origins = points.map((point) => point.dataOrigin).toSet().toList()
      ..sort();
    for (var originIndex = 0; originIndex < origins.length; originIndex++) {
      final origin = origins[originIndex];
      final series =
          points.where((point) => point.dataOrigin == origin).toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      final path = Path();
      for (var index = 0; index < series.length; index++) {
        final score = series[index].averageAnomalyScore;
        if (score == null) {
          continue;
        }
        final x = series.length == 1
            ? bounds.center.dx
            : bounds.left + bounds.width * index / (series.length - 1);
        final y =
            bounds.bottom - ((score - low) / (high - low)) * bounds.height;
        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
        canvas.drawCircle(
          Offset(x, y),
          3.5,
          Paint()..color = _seriesColor(originIndex, primary, secondary),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = _seriesColor(originIndex, primary, secondary)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    _drawEdgeLabels(canvas, size, low, high, labelColor);
  }

  @override
  bool shouldRepaint(covariant _MlTrendPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.labelColor != labelColor;
}

class _OriginLegend extends StatelessWidget {
  const _OriginLegend({required this.origins});

  final Set<String> origins;

  @override
  Widget build(BuildContext context) {
    final entries = origins.toList()..sort();
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        for (var index = 0; index < entries.length; index++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: _seriesColor(
                    index,
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.tertiary,
                  ),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(_originLabel(entries[index])),
            ],
          ),
      ],
    );
  }
}

class _Metric {
  const _Metric(this.label, this.value, this.icon, {this.emphasize = false});

  final String label;
  final String value;
  final IconData icon;
  final bool emphasize;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: metric.emphasize
          ? scheme.errorContainer
          : scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              metric.icon,
              color: metric.emphasize
                  ? scheme.onErrorContainer
                  : scheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    metric.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metric.value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: metric.emphasize ? scheme.onErrorContainer : null,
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

class _KeyValue extends StatelessWidget {
  const _KeyValue(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Text(value, textAlign: TextAlign.end),
      ],
    ),
  );
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 150,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}

class _ComparisonLine extends StatelessWidget {
  const _ComparisonLine({
    required this.label,
    required this.current,
    required this.previous,
  });

  final String label;
  final int current;
  final int previous;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text('Current $current'),
        const SizedBox(width: 14),
        Text('Previous $previous'),
      ],
    ),
  );
}

class _CenteredFailure extends StatelessWidget {
  const _CenteredFailure({required this.failure, required this.onRetry});

  final SmartInsightsFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: _FailureBanner(failure: failure, onRetry: onRetry),
    ),
  );
}

class _FailureBanner extends StatelessWidget {
  const _FailureBanner({required this.failure, required this.onRetry});

  final SmartInsightsFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(failure.message),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('smartInsights.retry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class _CenteredEmpty extends StatelessWidget {
  const _CenteredEmpty({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: _EmptyCard(icon: icon, title: title, message: message),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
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

void _drawEdgeLabels(
  Canvas canvas,
  Size size,
  double low,
  double high,
  Color color,
) {
  final painter = TextPainter(textDirection: TextDirection.ltr)
    ..text = TextSpan(
      text: _decimal(high),
      style: TextStyle(color: color, fontSize: 10),
    )
    ..layout(maxWidth: 34);
  painter.paint(canvas, const Offset(0, 5));
  painter.text = TextSpan(
    text: _decimal(low),
    style: TextStyle(color: color, fontSize: 10),
  );
  painter.layout(maxWidth: 34);
  painter.paint(canvas, Offset(0, size.height - 25));
}

Color _seriesColor(int index, Color primary, Color secondary) =>
    index.isEven ? primary : secondary;

String _dateLabel(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _compactDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}'
    '${value.month.toString().padLeft(2, '0')}'
    '${value.day.toString().padLeft(2, '0')}';

String _dateTimeLabel(DateTime? value) {
  if (value == null) {
    return 'Not available';
  }
  final local = value.toLocal();
  return '${_dateLabel(local)} ${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String _originLabel(String origin) => switch (origin) {
  'PHYSICAL' => 'Physical',
  'SIMULATED' => 'Simulated',
  'USER_ENTERED' => 'User-entered',
  'ALL' => 'All origins (separate)',
  _ => _humanize(origin),
};

String _humanize(String value) => value
    .toLowerCase()
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _percent(double? value) =>
    value == null ? 'Not available' : '${value.toStringAsFixed(1)}%';

String _temperature(double? value) =>
    value == null ? 'Not available' : '${value.toStringAsFixed(1)} °C';

String _decimal(double? value) =>
    value == null ? 'Not available' : value.toStringAsFixed(2);
