import 'dart:async';

import 'package:flutter/material.dart';

import '../../herd_guardian/data/herd_guardian_api_client.dart';
import '../../herd_guardian/data/herd_guardian_models.dart';
import '../../monitoring/data/monitoring_models.dart';
import '../data/smartcare_api_client.dart';
import '../data/smartcare_models.dart';

class SmartCareRecordLinksScreen extends StatefulWidget {
  const SmartCareRecordLinksScreen({
    required this.farmId,
    required this.animal,
    required this.record,
    required this.apiClient,
    required this.herdGuardianApiClient,
    required this.canWrite,
    required this.onDataChanged,
    super.key,
  });

  final int farmId;
  final AnimalResponse animal;
  final SmartCareHealthRecord record;
  final SmartCareApiClient apiClient;
  final HerdGuardianApiClient herdGuardianApiClient;
  final bool canWrite;
  final Future<void> Function() onDataChanged;

  @override
  State<SmartCareRecordLinksScreen> createState() =>
      _SmartCareRecordLinksScreenState();
}

class _SmartCareRecordLinksScreenState
    extends State<SmartCareRecordLinksScreen> {
  List<SmartCareHealthAlertLink> _links = const [];
  bool _isLoading = true;
  bool _isLinking = false;
  String? _failure;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Herd Guardian evidence')),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.record.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    '${widget.animal.name} · Record #${widget.record.recordId} · '
                    '${widget.record.recordType}',
                  ),
                  if (widget.record.summary != null) ...[
                    const SizedBox(height: 8),
                    Text(widget.record.summary!),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Linked monitoring evidence remains unchanged. '
                    'A detection is not a veterinary diagnosis, and linking it does not resolve an alert.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Linked evidence',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (widget.canWrite)
                FilledButton.tonalIcon(
                  key: const Key('smartCare.evidence.addLink'),
                  onPressed: _isLinking
                      ? null
                      : () => unawaited(_linkEvidence()),
                  icon: _isLinking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_link),
                  label: const Text('Link evidence'),
                ),
            ],
          ),
          if (_isLoading) const LinearProgressIndicator(),
          if (_failure != null)
            Card(
              key: const Key('smartCare.evidence.error'),
              child: ListTile(
                title: const Text('Evidence could not be loaded'),
                subtitle: Text(_failure!),
                trailing: IconButton(
                  key: const Key('smartCare.evidence.retry'),
                  tooltip: 'Retry',
                  onPressed: () => unawaited(_load()),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            ),
          if (!_isLoading && _failure == null && _links.isEmpty)
            const Card(
              key: Key('smartCare.evidence.empty'),
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'No Herd Guardian alerts or detections are linked.',
                ),
              ),
            ),
          ..._links.map(_linkCard),
        ],
      ),
    ),
  );

  Widget _linkCard(SmartCareHealthAlertLink link) {
    final linkLabel = link.alertId != null
        ? 'Alert #${link.alertId}'
        : 'Detection #${link.detectionId}';
    return Card(
      key: Key('smartCare.evidence.link.${link.linkId}'),
      child: ListTile(
        leading: Icon(
          link.alertId != null
              ? Icons.notifications_active_outlined
              : Icons.monitor_heart_outlined,
        ),
        title: Text(linkLabel),
        subtitle: Text(
          '${link.alertId != null ? 'Herd Guardian alert' : 'Herd Guardian detection'}'
          '${link.linkedAt == null ? '' : ' · Linked ${_dateTime(link.linkedAt!)}'}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _EvidenceDetailScreen(
              farmId: widget.farmId,
              animalId: widget.animal.id,
              link: link,
              herdGuardianApiClient: widget.herdGuardianApiClient,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _failure = null;
    });
    try {
      final links = await widget.apiClient.listAlertLinks(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        recordId: widget.record.recordId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _links = List.unmodifiable(links);
        _isLoading = false;
      });
    } on SmartCareApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = error.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _linkEvidence() async {
    final choice = await showDialog<_EvidenceChoice>(
      context: context,
      builder: (_) => _EvidencePickerDialog(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        herdGuardianApiClient: widget.herdGuardianApiClient,
      ),
    );
    if (choice == null) {
      return;
    }
    setState(() => _isLinking = true);
    try {
      await widget.apiClient.createAlertLink(
        farmId: widget.farmId,
        animalId: widget.animal.id,
        recordId: widget.record.recordId,
        request: SmartCareHealthAlertLinkRequest(
          alertId: choice.alertId,
          detectionId: choice.detectionId,
        ),
      );
      await _load();
      await widget.onDataChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Herd Guardian evidence linked.')),
        );
      }
    } on SmartCareApiException catch (error) {
      _showError(error.message);
    } finally {
      if (mounted) {
        setState(() => _isLinking = false);
      }
    }
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _EvidenceChoice {
  const _EvidenceChoice.alert(this.alertId) : detectionId = null;
  const _EvidenceChoice.detection(this.detectionId) : alertId = null;

  final int? alertId;
  final int? detectionId;
}

class _EvidencePickerDialog extends StatefulWidget {
  const _EvidencePickerDialog({
    required this.farmId,
    required this.animalId,
    required this.herdGuardianApiClient,
  });

  final int farmId;
  final int animalId;
  final HerdGuardianApiClient herdGuardianApiClient;

  @override
  State<_EvidencePickerDialog> createState() => _EvidencePickerDialogState();
}

class _EvidencePickerDialogState extends State<_EvidencePickerDialog> {
  List<HerdGuardianAlertResponse> _alerts = const [];
  List<HerdGuardianDetectionResponse> _detections = const [];
  String _kind = 'alert';
  int? _selectedId;
  bool _loading = true;
  String? _failure;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  List<int> get _availableIds => _kind == 'alert'
      ? _alerts.map((alert) => alert.alertId).toList(growable: false)
      : _detections
            .map((detection) => detection.detectionId)
            .toList(growable: false);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Select Herd Guardian evidence'),
    content: SizedBox(
      width: 520,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                key: Key('smartCare.evidence.options.loading'),
              ),
            )
          : _failure != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_failure!),
                TextButton.icon(
                  key: const Key('smartCare.evidence.options.retry'),
                  onPressed: () => unawaited(_load()),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'alert', label: Text('Alerts')),
                    ButtonSegment(
                      value: 'detection',
                      label: Text('Detections'),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (selection) => setState(() {
                    _kind = selection.first;
                    _selectedId = null;
                  }),
                ),
                const SizedBox(height: 12),
                if (_availableIds.isEmpty)
                  const Text(
                    'No matching evidence is available for this animal.',
                  )
                else
                  DropdownButtonFormField<int>(
                    key: const Key('smartCare.evidence.options.selector'),
                    initialValue: _selectedId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: _kind == 'alert' ? 'Alert' : 'Detection',
                    ),
                    items: _kind == 'alert'
                        ? _alerts
                              .map(
                                (alert) => DropdownMenuItem(
                                  value: alert.alertId,
                                  child: Text(
                                    'Alert #${alert.alertId} · ${alert.state} · '
                                    '${alert.evidence.category}',
                                  ),
                                ),
                              )
                              .toList(growable: false)
                        : _detections
                              .map(
                                (detection) => DropdownMenuItem(
                                  value: detection.detectionId,
                                  child: Text(
                                    'Detection #${detection.detectionId} · '
                                    '${detection.category} · ${detection.severity}',
                                  ),
                                ),
                              )
                              .toList(growable: false),
                    onChanged: (id) => setState(() => _selectedId = id),
                  ),
              ],
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(
        key: const Key('smartCare.evidence.options.link'),
        onPressed: _selectedId == null || _loading || _failure != null
            ? null
            : () => Navigator.pop(
                context,
                _kind == 'alert'
                    ? _EvidenceChoice.alert(_selectedId!)
                    : _EvidenceChoice.detection(_selectedId!),
              ),
        child: const Text('Link selected'),
      ),
    ],
  );

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final responses = await Future.wait<Object>([
        _loadAlerts(),
        _loadDetections(),
      ]);
      if (!mounted) {
        return;
      }
      setState(() {
        _alerts = responses[0] as List<HerdGuardianAlertResponse>;
        _detections = responses[1] as List<HerdGuardianDetectionResponse>;
        _loading = false;
      });
    } on HerdGuardianApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = error.message;
        _loading = false;
      });
    }
  }

  Future<List<HerdGuardianAlertResponse>> _loadAlerts() async {
    final first = await widget.herdGuardianApiClient.listIncidents(
      farmId: widget.farmId,
      page: 0,
      size: 100,
    );
    final items = [...first.content];
    for (var page = 1; page < first.totalPages; page++) {
      final next = await widget.herdGuardianApiClient.listIncidents(
        farmId: widget.farmId,
        page: page,
        size: 100,
      );
      items.addAll(next.content);
    }
    return items
        .where((alert) => alert.animalId == widget.animalId)
        .toList(growable: false);
  }

  Future<List<HerdGuardianDetectionResponse>> _loadDetections() async {
    final first = await widget.herdGuardianApiClient.listDetections(
      farmId: widget.farmId,
      animalId: widget.animalId,
      page: 0,
      size: 100,
    );
    final items = [...first.content];
    for (var page = 1; page < first.totalPages; page++) {
      final next = await widget.herdGuardianApiClient.listDetections(
        farmId: widget.farmId,
        animalId: widget.animalId,
        page: page,
        size: 100,
      );
      items.addAll(next.content);
    }
    return items;
  }
}

class _EvidenceDetailScreen extends StatefulWidget {
  const _EvidenceDetailScreen({
    required this.farmId,
    required this.animalId,
    required this.link,
    required this.herdGuardianApiClient,
  });

  final int farmId;
  final int animalId;
  final SmartCareHealthAlertLink link;
  final HerdGuardianApiClient herdGuardianApiClient;

  @override
  State<_EvidenceDetailScreen> createState() => _EvidenceDetailScreenState();
}

class _EvidenceDetailScreenState extends State<_EvidenceDetailScreen> {
  HerdGuardianAlertResponse? _alert;
  HerdGuardianDetectionResponse? _detection;
  String? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.link.alertId == null
            ? 'Detection #${widget.link.detectionId}'
            : 'Alert #${widget.link.alertId}',
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_failure != null)
          Card(
            child: ListTile(
              title: const Text('Evidence detail could not be loaded'),
              subtitle: Text(_failure!),
              trailing: IconButton(
                tooltip: 'Retry',
                onPressed: () => unawaited(_load()),
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
        if (_alert != null) ...[
          _EvidenceCard(detection: _alert!.evidence, alert: _alert),
          Card(
            child: ListTile(
              title: const Text('Alert state'),
              subtitle: Text(_alert!.state),
              trailing: Text(
                'Supporting detections: ${_alert!.supportingDetectionCount}',
              ),
            ),
          ),
        ] else if (_detection != null)
          _EvidenceCard(detection: _detection!),
      ],
    ),
  );

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final alertId = widget.link.alertId;
      if (alertId != null) {
        final alert = await widget.herdGuardianApiClient.getAlert(
          farmId: widget.farmId,
          alertId: alertId,
        );
        if (!mounted) {
          return;
        }
        setState(() {
          _alert = alert;
          _detection = null;
          _loading = false;
        });
        return;
      }

      final detectionId = widget.link.detectionId;
      if (detectionId == null) {
        throw const FormatException(
          'Linked evidence has no target identifier.',
        );
      }
      final detection = await _findDetection(detectionId);
      if (!mounted) {
        return;
      }
      setState(() {
        _detection = detection;
        _alert = null;
        _loading = false;
      });
    } on HerdGuardianApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = error.message;
        _loading = false;
      });
    } on FormatException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = error.message;
        _loading = false;
      });
    }
  }

  Future<HerdGuardianDetectionResponse> _findDetection(int detectionId) async {
    final first = await widget.herdGuardianApiClient.listDetections(
      farmId: widget.farmId,
      animalId: widget.animalId,
      page: 0,
      size: 100,
    );
    for (final detection in first.content) {
      if (detection.detectionId == detectionId) {
        return detection;
      }
    }
    for (var page = 1; page < first.totalPages; page++) {
      final response = await widget.herdGuardianApiClient.listDetections(
        farmId: widget.farmId,
        animalId: widget.animalId,
        page: page,
        size: 100,
      );
      for (final detection in response.content) {
        if (detection.detectionId == detectionId) {
          return detection;
        }
      }
    }
    throw const FormatException(
      'The linked detection is no longer available for this animal.',
    );
  }
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({required this.detection, this.alert});

  final HerdGuardianDetectionResponse detection;
  final HerdGuardianAlertResponse? alert;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            alert == null
                ? 'Herd Guardian detection'
                : 'Herd Guardian alert evidence',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          _line('Signal', detection.category),
          _line(
            'Observed value',
            '${detection.observedValue} ${detection.unit}',
          ),
          _line('Severity', detection.severity),
          _line('Detection source', detection.source),
          _line('Measured', _timestamp(detection.measuredAt)),
          _line('Recorded explanation', detection.explanation),
          if (detection.source.toUpperCase().contains('ML'))
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'This machine-learning signal is an anomaly indicator, not a diagnosis or probability of disease.',
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Monitoring evidence is not a veterinary diagnosis. This view does not change alert status.',
            ),
          ),
        ],
      ),
    ),
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text('$label: $value'),
  );
}

String _dateTime(DateTime value) {
  final local = value.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String _timestamp(DateTime value) => _dateTime(value);
