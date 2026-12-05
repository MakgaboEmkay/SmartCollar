import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/smartcollar_api.dart';
import 'telemetry_chart.dart';

const _forest = Color(0xFF193D32);
const _green = Color(0xFF245C49);
const _ink = Color(0xFF26332B);
const _muted = Color(0xFF68756D);
const _line = Color(0xFFE5EAE5);

enum ScannerHistoryRange {
  day('24 hours', Duration(hours: 24)),
  week('7 days', Duration(days: 7)),
  month('30 days', Duration(days: 30));

  const ScannerHistoryRange(this.label, this.duration);

  final String label;
  final Duration duration;
}

class SensorScannersScreen extends StatefulWidget {
  const SensorScannersScreen({
    required this.api,
    required this.onOpenDashboard,
    required this.onOpenSimulation,
    required this.onOpenTroubleshooting,
    required this.onSignOut,
    this.userName,
    super.key,
  });

  final DashboardSource api;
  final VoidCallback onOpenDashboard;
  final VoidCallback onOpenSimulation;
  final VoidCallback onOpenTroubleshooting;
  final VoidCallback onSignOut;
  final String? userName;

  @override
  State<SensorScannersScreen> createState() => _SensorScannersScreenState();
}

class _SensorScannersScreenState extends State<SensorScannersScreen> {
  List<Farm> _farms = const [];
  FarmDashboard? _dashboard;
  List<Telemetry> _history = const [];
  int _historyTotalElements = 0;
  int? _selectedFarmId;
  int? _selectedAnimalId;
  ScannerHistoryRange _range = ScannerHistoryRange.day;
  bool _loadingDashboard = true;
  bool _loadingHistory = false;
  String? _dashboardError;
  String? _historyError;
  DateTime? _lastSuccessfulRefresh;
  int _dashboardVersion = 0;
  int _historyVersion = 0;

  Animal? get _selectedAnimal {
    for (final animal in _dashboard?.animals ?? const <Animal>[]) {
      if (animal.id == _selectedAnimalId) return animal;
    }
    return null;
  }

  CollarReading? get _selectedCollar {
    final animalId = _selectedAnimalId;
    if (animalId == null) return null;
    final collars = (_dashboard?.collars ?? const <CollarReading>[])
        .where((collar) => collar.animalId == animalId)
        .toList()
      ..sort((first, second) {
        if (first.active != second.active) return first.active ? -1 : 1;
        return (second.lastSeenAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(
          first.lastSeenAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        );
      });
    return collars.isEmpty ? null : collars.first;
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard({int? farmId}) async {
    final version = ++_dashboardVersion;
    setState(() {
      _loadingDashboard = true;
      _dashboardError = null;
    });

    try {
      final farms = _farms.isEmpty ? await widget.api.getFarms() : _farms;
      if (farms.isEmpty) {
        if (!mounted || version != _dashboardVersion) return;
        setState(() {
          _farms = farms;
          _dashboard = null;
          _selectedFarmId = null;
          _selectedAnimalId = null;
          _loadingDashboard = false;
          _history = const [];
        });
        return;
      }

      final preferredFarmId = farmId ?? _selectedFarmId;
      final farm =
          farms.where((item) => item.id == preferredFarmId).firstOrNull ??
              farms.first;
      final dashboard = await widget.api.getDashboard(farm.id);
      final selectedAnimalId =
          dashboard.animals.any((animal) => animal.id == _selectedAnimalId)
              ? _selectedAnimalId
              : dashboard.animals.firstOrNull?.id;

      if (!mounted || version != _dashboardVersion) return;
      setState(() {
        _farms = farms;
        _selectedFarmId = farm.id;
        _dashboard = dashboard;
        _selectedAnimalId = selectedAnimalId;
        _loadingDashboard = false;
        _lastSuccessfulRefresh = DateTime.now();
      });
      await _loadHistory();
    } on ApiException catch (error) {
      if (!mounted || version != _dashboardVersion) return;
      setState(() {
        _dashboardError = error.message;
        _loadingDashboard = false;
      });
    } on Exception {
      if (!mounted || version != _dashboardVersion) return;
      setState(() {
        _dashboardError =
            'Unable to load farm telemetry. Check the connection and try again.';
        _loadingDashboard = false;
      });
    }
  }

  Future<void> _loadHistory() async {
    final version = ++_historyVersion;
    final farmId = _selectedFarmId;
    final collar = _selectedCollar;
    if (farmId == null || collar == null) {
      setState(() {
        _history = const [];
        _historyTotalElements = 0;
        _historyError = null;
        _loadingHistory = false;
      });
      return;
    }

    setState(() {
      _history = const [];
      _historyTotalElements = 0;
      _historyError = null;
      _loadingHistory = true;
    });
    final now = DateTime.now().toUtc();
    try {
      final page = await widget.api.getTelemetryHistory(
        farmId: farmId,
        collarId: collar.id,
        from: now.subtract(_range.duration),
        to: now,
      );
      if (!mounted || version != _historyVersion) return;
      final sorted = page.content.toList()
        ..sort(
          (first, second) =>
              (first.measuredAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                  .compareTo(
            second.measuredAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          ),
        );
      setState(() {
        _history = sorted;
        _historyTotalElements = page.totalElements;
      });
    } on ApiException catch (error) {
      if (mounted && version == _historyVersion) {
        setState(() => _historyError = error.message);
      }
    } on Exception {
      if (mounted && version == _historyVersion) {
        setState(
          () => _historyError = 'Telemetry history could not be loaded.',
        );
      }
    } finally {
      if (mounted && version == _historyVersion) {
        setState(() => _loadingHistory = false);
      }
    }
  }

  void _selectAnimal(int? animalId) {
    if (animalId == null || animalId == _selectedAnimalId) return;
    setState(() => _selectedAnimalId = animalId);
    _loadHistory();
  }

  Future<void> _selectFarm(int? farmId) async {
    if (farmId == null || farmId == _selectedFarmId) return;
    await _loadDashboard(farmId: farmId);
  }

  Future<void> _selectRange(ScannerHistoryRange? range) async {
    if (range == null || range == _range) return;
    setState(() => _range = range);
    await _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 1050;
        return Scaffold(
          drawer: compact ? Drawer(child: _navigation()) : null,
          body: Row(
            children: [
              if (!compact) SizedBox(width: 248, child: _navigation()),
              Expanded(
                child: Column(
                  children: [
                    _header(compact),
                    Expanded(child: _body(compact)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _navigation() {
    return Material(
      color: _forest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.pets, color: Colors.white),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'SmartCollar',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 34),
            const Padding(
              padding: EdgeInsets.only(left: 12, bottom: 10),
              child: Text(
                'MONITORING',
                style: TextStyle(
                  color: Color(0xFFA8BEB2),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            _navigationItem(
              Icons.dashboard_outlined,
              'Farmer Dashboard',
              onTap: widget.onOpenDashboard,
            ),
            _navigationItem(
              Icons.view_in_ar_outlined,
              'Collar Simulation',
              onTap: widget.onOpenSimulation,
            ),
            _navigationItem(
              Icons.sensors,
              'Sensor Scanners',
              selected: true,
              onTap: () => Navigator.of(context).maybePop(),
            ),
            _navigationItem(
              Icons.build_outlined,
              'Collar Troubleshooting',
              onTap: widget.onOpenTroubleshooting,
            ),
            const Spacer(),
            const Divider(color: Color(0xFF426154)),
            ListTile(
              dense: true,
              leading: const Icon(Icons.person_outline, color: Colors.white70),
              title: Text(
                widget.userName ?? 'Farmer account',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.logout, color: Colors.white70),
              title: const Text(
                'Sign out',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: widget.onSignOut,
            ),
          ],
        ),
      ),
    );
  }

  Widget _navigationItem(
    IconData icon,
    String label, {
    bool selected = false,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      selected: selected,
      selectedTileColor: const Color(0xFF315847),
      leading: Icon(icon, color: Colors.white70),
      title: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      onTap: onTap,
    );
  }

  Widget _header(bool compact) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 28,
        vertical: 14,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          if (compact) ...[
            IconButton(
              tooltip: 'Open navigation',
              onPressed: () => Scaffold.of(context).openDrawer(),
              icon: const Icon(Icons.menu),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sensor Scanners',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  _dashboard?.farm.name ?? 'Farm telemetry',
                  style: const TextStyle(color: _muted),
                ),
              ],
            ),
          ),
          if (_farms.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: DropdownButtonFormField<int>(
                initialValue: _selectedFarmId,
                isExpanded: true,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Farm',
                  border: OutlineInputBorder(),
                ),
                items: _farms
                    .map(
                      (farm) => DropdownMenuItem(
                        value: farm.id,
                        child: Text(
                          farm.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _loadingDashboard ? null : _selectFarm,
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Refresh telemetry from backend',
            onPressed: _loadingDashboard
                ? null
                : () => _loadDashboard(farmId: _selectedFarmId),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }

  Widget _body(bool compact) {
    if (_loadingDashboard && _dashboard == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_dashboardError != null && _dashboard == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Sensor data unavailable',
            message: _dashboardError!,
            action: FilledButton.icon(
              onPressed: () => _loadDashboard(),
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ),
        ),
      );
    }
    if (_farms.isEmpty) {
      return const Center(
        child: _EmptyState(
          icon: Icons.agriculture_outlined,
          title: 'No farms found',
          message: 'Your account does not have a farm available to scan.',
        ),
      );
    }
    final dashboard = _dashboard;
    if (dashboard == null) return const SizedBox.shrink();

    final animal = _selectedAnimal;
    final collar = _selectedCollar;
    final telemetry = collar?.latestTelemetry;
    final staleAfter = dashboard.telemetryStaleAfterSeconds;
    final freshness = _freshnessLabel(telemetry, staleAfter);
    final latestAt = telemetry?.receivedAt ?? telemetry?.measuredAt;

    return RefreshIndicator(
      onRefresh: () => _loadDashboard(farmId: _selectedFarmId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 28,
          22,
          compact ? 14 : 28,
          32,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sensor readings',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: _ink,
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${animal?.tagIdentifier ?? 'Select an animal'} · '
                      '${collar?.deviceIdentifier ?? (collar == null ? 'No collar' : 'Collar ${collar.id}')}',
                      style: const TextStyle(color: _muted),
                    ),
                    Text(
                      'Backend telemetry · ${_originLabel(telemetry?.dataOrigin)} · '
                      'Last reading ${_formatDateTime(latestAt)}',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    Text(
                      'Last successful refresh '
                      '${_formatDateTime(_lastSuccessfulRefresh)}',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (_loadingDashboard || _loadingHistory)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_dashboardError != null) ...[
            const SizedBox(height: 12),
            _InlineNotice(message: _dashboardError!, isError: true),
          ],
          const SizedBox(height: 16),
          _selectionPanel(dashboard),
          const SizedBox(height: 16),
          _summaryCards(
            animal: animal,
            collar: collar,
            telemetry: telemetry,
            freshness: freshness,
            width: MediaQuery.sizeOf(context).width,
          ),
          const SizedBox(height: 24),
          _sensorSection(
            telemetry: telemetry,
            freshness: freshness,
            width: MediaQuery.sizeOf(context).width,
          ),
          const SizedBox(height: 18),
          _dataIntegrityNote(),
        ],
      ),
    );
  }

  Widget _selectionPanel(FarmDashboard dashboard) {
    final animals = dashboard.animals;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 660;
            final selection = DropdownButtonFormField<int>(
              initialValue: _selectedAnimalId,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Selected animal',
                border: OutlineInputBorder(),
              ),
              items: animals
                  .map(
                    (animal) => DropdownMenuItem(
                      value: animal.id,
                      child: Text(
                        '${animal.tagIdentifier}${animal.name == null ? '' : ' · ${animal.name}'}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _selectAnimal,
            );
            final range = DropdownButtonFormField<ScannerHistoryRange>(
              initialValue: _range,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'History range',
                border: OutlineInputBorder(),
              ),
              items: ScannerHistoryRange.values
                  .map(
                    (range) => DropdownMenuItem(
                      value: range,
                      child: Text(range.label),
                    ),
                  )
                  .toList(),
              onChanged: _loadingHistory ? null : _selectRange,
            );
            if (stack) {
              return Column(
                children: [
                  selection,
                  const SizedBox(height: 12),
                  range,
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _freshnessChip(_freshnessLabel(
                      _selectedCollar?.latestTelemetry,
                      dashboard.telemetryStaleAfterSeconds,
                    )),
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: selection),
                const SizedBox(width: 12),
                SizedBox(width: 190, child: range),
                const SizedBox(width: 12),
                _freshnessChip(_freshnessLabel(
                  _selectedCollar?.latestTelemetry,
                  dashboard.telemetryStaleAfterSeconds,
                )),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _sensorSection({
    required Telemetry? telemetry,
    required String freshness,
    required double width,
  }) {
    final columns = width >= 1400
        ? 3
        : width >= 900
            ? 2
            : 1;
    final availableWidth = width - (width >= 1050 ? 248 : 0);
    final cardWidth = (availableWidth - (columns - 1) * 16 - 56) / columns;
    final sensors = <Widget>[
      _numericScanner(
        title: 'Temperature Scanner',
        description:
            'Recorded collar temperature. No thermal image is available.',
        icon: Icons.device_thermostat_outlined,
        unit: '°C',
        latestValue: telemetry?.temperatureC,
        valueFor: (reading) => reading.temperatureC,
        freshness: freshness,
        decimals: 1,
      ),
      _numericScanner(
        title: 'Heartbeat Scanner',
        description:
            'Recorded heartbeat rate; a missing value stays unavailable.',
        icon: Icons.favorite_border,
        unit: 'BPM',
        latestValue: telemetry?.heartbeatBpm,
        valueFor: (reading) => reading.heartbeatBpm,
        freshness: freshness,
      ),
      _numericScanner(
        title: 'Movement Steps Scanner',
        description: 'Recorded movement step count for the selected collar.',
        icon: Icons.directions_walk_outlined,
        unit: 'steps',
        latestValue: telemetry?.movementSteps,
        valueFor: (reading) => reading.movementSteps,
        freshness: freshness,
      ),
      _numericScanner(
        title: 'Activity Scanner',
        description: 'Backend-reported activity percentage and movement state.',
        icon: Icons.show_chart,
        unit: '%',
        latestValue: telemetry?.activityPercent,
        valueFor: (reading) => reading.activityPercent,
        freshness: freshness,
        decimals: 1,
        detail: telemetry?.movementState ?? 'Movement state unavailable',
        percentage: true,
      ),
      _gpsScanner(telemetry, freshness),
      _numericScanner(
        title: 'Battery Scanner',
        description: 'Backend-reported collar battery percentage.',
        icon: Icons.battery_5_bar_outlined,
        unit: '%',
        latestValue: telemetry?.batteryPercent,
        valueFor: (reading) => reading.batteryPercent,
        freshness: freshness,
        decimals: 1,
        detail: telemetry?.batteryCondition ?? 'Battery condition unavailable',
        percentage: true,
      ),
      _numericScanner(
        title: 'LoRa Signal Scanner',
        description: 'Received signal strength from the telemetry record.',
        icon: Icons.wifi_tethering,
        unit: 'dBm',
        latestValue: telemetry?.loraRssiDbm,
        valueFor: (reading) => reading.loraRssiDbm,
        freshness: freshness,
        detail: _communicationLabel(telemetry?.loraCommunicationStatus),
      ),
      _statusScanner(
        title: 'ESP32 Status Scanner',
        description: 'Controller status reported with the latest telemetry.',
        icon: Icons.memory_outlined,
        status: _knownStatus(telemetry?.esp32Status),
        detail: 'Source: ${_originLabel(telemetry?.dataOrigin)}',
        freshness: freshness,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sensor Scanners',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: _ink,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text(
                    'Recorded signals for ${_selectedAnimal?.tagIdentifier ?? 'the selected animal'} · '
                    'last sample ${_formatDateTime(telemetry?.receivedAt ?? telemetry?.measuredAt)}',
                    style: const TextStyle(color: _muted),
                  ),
                ],
              ),
            ),
            if (_loadingHistory)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        if (_historyError != null) ...[
          const SizedBox(height: 12),
          _InlineNotice(message: _historyError!, isError: true),
        ],
        const SizedBox(height: 8),
        Text(
          _historyTotalElements == 0
              ? 'No history records returned for this period.'
              : 'Showing ${_history.length} of $_historyTotalElements history records.',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: sensors
              .map(
                (sensor) => SizedBox(
                  width: cardWidth.clamp(280, 620),
                  child: sensor,
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _numericScanner({
    required String title,
    required String description,
    required IconData icon,
    required String unit,
    required num? latestValue,
    required num? Function(Telemetry) valueFor,
    required String freshness,
    int decimals = 0,
    String? detail,
    bool percentage = false,
  }) {
    final displayValue = _numericLabel(
      latestValue,
      unit: unit,
      freshness: freshness,
      decimals: decimals,
    );
    final progressValue =
        percentage && latestValue != null && freshness == 'Current'
            ? (latestValue.toDouble().clamp(0, 100) / 100)
            : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _scannerHeading(icon, title),
            const SizedBox(height: 6),
            Text(
              description,
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    displayValue,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: latestValue == null || freshness != 'Current'
                              ? _muted
                              : _ink,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                _freshnessChip(freshness),
              ],
            ),
            if (detail != null) ...[
              const SizedBox(height: 4),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
            if (percentage) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: progressValue,
                color: _green,
                backgroundColor: const Color(0xFFE6ECE7),
                minHeight: 6,
              ),
            ],
            const SizedBox(height: 12),
            TelemetryTrend(
              title: 'Recent history',
              unit: unit,
              color: _green,
              readings: _history,
              valueFor: valueFor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _gpsScanner(Telemetry? telemetry, String freshness) {
    return _statusScanner(
      title: 'GPS Location Scanner',
      description: 'No map or location estimate is created from missing fixes.',
      icon: Icons.my_location_outlined,
      status: _gpsLabel(telemetry, freshness),
      detail: _formatCoordinates(telemetry, freshness),
      freshness: freshness,
    );
  }

  Widget _statusScanner({
    required String title,
    required String description,
    required IconData icon,
    required String status,
    required String detail,
    required String freshness,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _scannerHeading(icon, title),
            const SizedBox(height: 6),
            Text(
              description,
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 18),
            Text(
              status,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: status.toUpperCase().contains('UNKNOWN') ||
                            status == 'Unavailable'
                        ? _muted
                        : _ink,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(detail, style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 16),
            _freshnessChip(freshness),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),
            const Text(
              'Location/status details are from the persisted backend reading.',
              style: TextStyle(color: _muted, fontSize: 12, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scannerHeading(IconData icon, String title) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF1EC),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: _green, size: 20),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _freshnessChip(String freshness) {
    final isCurrent = freshness == 'Current';
    final label = switch (freshness) {
      'Current' => 'CURRENT',
      'Stale' => 'STALE · UNKNOWN',
      'No telemetry' => 'NO TELEMETRY',
      _ => 'UNKNOWN',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: isCurrent ? const Color(0xFFEAF1EC) : const Color(0xFFF0F2F0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isCurrent ? _green : _muted,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.45,
        ),
      ),
    );
  }

  Widget _dataIntegrityNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1EC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E5DA)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: _green, size: 19),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Scanners display authenticated backend telemetry only. A missing or stale value is not a healthy reading. Rumen pH, thermal images, and sensor measurements not present in the backend response are not shown.',
              style: TextStyle(color: _ink, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCards({
    required Animal? animal,
    required CollarReading? collar,
    required Telemetry? telemetry,
    required String freshness,
    required double width,
  }) {
    final data = [
      _SummaryCardData(
        icon: Icons.pets_outlined,
        label: 'Selected animal',
        value: animal?.tagIdentifier ?? 'Unavailable',
        detail: collar?.deviceIdentifier ??
            (collar == null ? 'No registered collar' : 'Collar ${collar.id}'),
      ),
      _SummaryCardData(
        icon: Icons.device_thermostat_outlined,
        label: 'Temperature',
        value: _numericLabel(
          telemetry?.temperatureC,
          unit: '°C',
          freshness: freshness,
          decimals: 1,
        ),
        detail: _freshnessDescription(freshness),
      ),
      _SummaryCardData(
        icon: Icons.favorite_border,
        label: 'Heartbeat',
        value: _numericLabel(
          telemetry?.heartbeatBpm,
          unit: 'BPM',
          freshness: freshness,
        ),
        detail: _freshnessDescription(freshness),
      ),
      _SummaryCardData(
        icon: Icons.directions_walk_outlined,
        label: 'Movement',
        value: _numericLabel(
          telemetry?.movementSteps,
          unit: 'steps',
          freshness: freshness,
        ),
        detail: _freshnessDescription(freshness),
      ),
    ];
    final contentWidth = width - (width >= 1050 ? 248 : 0);
    final columns = contentWidth >= 1000
        ? 4
        : contentWidth >= 560
            ? 2
            : 1;
    final cardWidth = (contentWidth - (columns - 1) * 12 - 56) / columns;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: data
          .map(
            (item) => SizedBox(
              width: cardWidth.clamp(220, 520),
              child: _SummaryCard(data: item),
            ),
          )
          .toList(),
    );
  }
}

class _SummaryCardData {
  const _SummaryCardData({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.data});

  final _SummaryCardData data;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1EC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(data.icon, color: _green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data.label, style: const TextStyle(color: _muted)),
                  const SizedBox(height: 4),
                  Text(
                    data.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    data.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 11),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 40, color: _muted),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center),
        if (action != null) ...[
          const SizedBox(height: 16),
          action!,
        ],
      ],
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFF9A4138) : _green;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFF9EDEA) : const Color(0xFFEAF1EC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isError ? const Color(0xFFEAD1CD) : const Color(0xFFD8E5DA),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(message, style: TextStyle(color: color))),
        ],
      ),
    );
  }
}

String _freshnessLabel(Telemetry? telemetry, int staleAfterSeconds) {
  if (telemetry == null) return 'No telemetry';
  final timestamp = telemetry.receivedAt ?? telemetry.measuredAt;
  if (timestamp == null) return 'Unknown · no timestamp';
  final age = DateTime.now().toUtc().difference(timestamp.toUtc());
  if (age.isNegative) return 'Unknown · future timestamp';
  if (age.inSeconds > staleAfterSeconds) return 'Stale';
  return 'Current';
}

String _numericLabel(
  num? value, {
  required String unit,
  required String freshness,
  int decimals = 0,
}) {
  if (value == null) return 'Unavailable';
  if (freshness != 'Current') return 'UNKNOWN';
  final formatted = value is int ? '$value' : value.toStringAsFixed(decimals);
  return '$formatted $unit';
}

String _freshnessDescription(String freshness) => switch (freshness) {
      'Current' => 'Within the backend freshness window',
      'Stale' => 'UNKNOWN · reading is stale',
      'No telemetry' => 'No telemetry returned',
      _ => 'Freshness unknown',
    };

String _originLabel(String? value) => switch (value?.toUpperCase()) {
      'PHYSICAL' => 'Physical',
      'SIMULATED' => 'Simulated',
      _ => 'Unknown',
    };

String _formatDateTime(DateTime? value) {
  if (value == null) return 'Unavailable';
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$month/$day/${local.year} $hour:$minute';
}

String _communicationLabel(String? value) {
  if (value == null || value.trim().isEmpty) return 'Unknown';
  final status = value.toUpperCase();
  if (status.contains('FAIL') ||
      status.contains('ERROR') ||
      status.contains('LOST') ||
      status.contains('DISCONNECT')) {
    return 'Communication issue · $value';
  }
  if (status == 'CONNECTED' || status == 'ONLINE' || status == 'OK') {
    return 'Connected';
  }
  return 'Unknown · $value';
}

String _gpsLabel(Telemetry? telemetry, String freshness) {
  if (telemetry == null) return 'Unavailable';
  if (freshness != 'Current') return 'UNKNOWN · $freshness';
  final status = telemetry.gpsFixStatus?.toUpperCase();
  const validStatuses = {
    'FIX',
    'FIXED',
    'VALID',
    'GPS_FIX',
    '3D_FIX',
    'FIX_2D',
    'FIX_3D',
  };
  if (status == null || !validStatuses.contains(status)) {
    return 'Unavailable${status == null ? '' : ' · $status'}';
  }
  return 'GPS fix confirmed';
}

String _formatCoordinates(Telemetry? telemetry, String freshness) {
  if (telemetry == null) return 'Coordinates unavailable';
  if (freshness != 'Current') return 'Coordinates UNKNOWN · $freshness';
  final latitude = telemetry.gpsLatitude;
  final longitude = telemetry.gpsLongitude;
  if (_gpsLabel(telemetry, freshness) != 'GPS fix confirmed' ||
      latitude == null ||
      longitude == null) {
    return 'Coordinates unavailable';
  }
  return '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

String _knownStatus(String? value) {
  if (value == null || value.trim().isEmpty) return 'Unavailable';
  return value;
}
