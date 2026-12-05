import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/smartcollar_api.dart';

const _forest = Color(0xFF193D32);
const _green = Color(0xFF245C49);
const _ink = Color(0xFF26332B);
const _muted = Color(0xFF68756D);
const _line = Color(0xFFE5EAE5);

class CollarTroubleshootingScreen extends StatefulWidget {
  const CollarTroubleshootingScreen({
    required this.api,
    required this.onOpenDashboard,
    required this.onOpenSimulation,
    required this.onOpenScanners,
    required this.onSignOut,
    this.userName,
    super.key,
  });

  final DashboardSource api;
  final VoidCallback onOpenDashboard;
  final VoidCallback onOpenSimulation;
  final VoidCallback onOpenScanners;
  final VoidCallback onSignOut;
  final String? userName;

  @override
  State<CollarTroubleshootingScreen> createState() =>
      _CollarTroubleshootingScreenState();
}

class _CollarTroubleshootingScreenState
    extends State<CollarTroubleshootingScreen> {
  List<Farm> _farms = const [];
  FarmDashboard? _dashboard;
  int? _selectedFarmId;
  int? _selectedAnimalId;
  bool _loading = true;
  String? _error;
  DateTime? _lastSuccessfulRefresh;
  int _loadVersion = 0;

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
    return collars.firstOrNull;
  }

  Telemetry? get _telemetry => _selectedCollar?.latestTelemetry;

  String get _freshness => _freshnessOf(
        _telemetry,
        _dashboard?.telemetryStaleAfterSeconds ?? 0,
      );

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard({int? farmId}) async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final farms = _farms.isEmpty ? await widget.api.getFarms() : _farms;
      if (farms.isEmpty) {
        if (!mounted || version != _loadVersion) return;
        setState(() {
          _farms = farms;
          _dashboard = null;
          _selectedFarmId = null;
          _selectedAnimalId = null;
          _loading = false;
        });
        return;
      }

      final requestedFarmId = farmId ?? _selectedFarmId;
      final farm =
          farms.where((item) => item.id == requestedFarmId).firstOrNull ??
              farms.first;
      final dashboard = await widget.api.getDashboard(farm.id);
      final selectedAnimalId =
          dashboard.animals.any((animal) => animal.id == _selectedAnimalId)
              ? _selectedAnimalId
              : dashboard.animals.firstOrNull?.id;

      if (!mounted || version != _loadVersion) return;
      setState(() {
        _farms = farms;
        _dashboard = dashboard;
        _selectedFarmId = farm.id;
        _selectedAnimalId = selectedAnimalId;
        _loading = false;
        _lastSuccessfulRefresh = DateTime.now();
      });
    } on ApiException catch (error) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on Exception {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _error =
            'Unable to load collar telemetry. Check the connection and retry.';
        _loading = false;
      });
    }
  }

  Future<void> _selectFarm(int? farmId) async {
    if (farmId == null || farmId == _selectedFarmId) return;
    await _loadDashboard(farmId: farmId);
  }

  void _selectAnimal(int? animalId) {
    if (animalId == null || animalId == _selectedAnimalId) return;
    setState(() => _selectedAnimalId = animalId);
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
              Icons.sensors_outlined,
              'Sensor Scanners',
              onTap: widget.onOpenScanners,
            ),
            _navigationItem(
              Icons.build_outlined,
              'Collar Troubleshooting',
              selected: true,
              onTap: () => Navigator.of(context).maybePop(),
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
                  'Collar Troubleshooting',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  _dashboard?.farm.name ?? 'Sensor diagnostics',
                  style: const TextStyle(color: _muted),
                ),
              ],
            ),
          ),
          if (_farms.isNotEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 140 : 240),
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
                onChanged: _loading ? null : _selectFarm,
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Refresh telemetry from backend',
            onPressed:
                _loading ? null : () => _loadDashboard(farmId: _selectedFarmId),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }

  Widget _body(bool compact) {
    if (_loading && _dashboard == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _dashboard == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Telemetry unavailable',
            message: _error!,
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
          message:
              'Your account does not have a farm available to troubleshoot.',
        ),
      );
    }
    final dashboard = _dashboard;
    if (dashboard == null) return const SizedBox.shrink();
    final telemetry = _telemetry;
    final freshness = _freshness;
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
                      'Troubleshoot a collar',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: _ink,
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Review the latest reported sensor and communication data.',
                      style: const TextStyle(color: _muted),
                    ),
                  ],
                ),
              ),
              if (_loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _Notice(message: _error!, isError: true),
          ],
          const SizedBox(height: 16),
          _selectionPanel(dashboard),
          const SizedBox(height: 16),
          _advisoryBanner(),
          const SizedBox(height: 20),
          _sectionTitle(
            'Connection overview',
            'Readings shown here come from the selected collar’s latest backend record.',
          ),
          const SizedBox(height: 12),
          _responsiveGrid(
            context,
            [
              _overviewCard(
                icon: Icons.sensors,
                label: 'Telemetry freshness',
                value: freshness.toUpperCase(),
                detail: 'Last received ${_formatDateTime(latestAt)}',
                tone: _freshnessTone(freshness),
              ),
              _overviewCard(
                icon: Icons.wifi_tethering,
                label: 'LoRa communication',
                value: _communicationStatus(telemetry, freshness),
                detail:
                    'Reported RSSI ${telemetry?.loraRssiDbm?.toString() ?? 'unavailable'} dBm',
                tone: _communicationTone(telemetry, freshness),
              ),
              _overviewCard(
                icon: Icons.battery_5_bar_outlined,
                label: 'Battery reading',
                value:
                    telemetry?.batteryPercent == null || freshness != 'Current'
                        ? 'UNKNOWN'
                        : '${telemetry!.batteryPercent!.toStringAsFixed(0)}%',
                detail:
                    'Backend condition ${_displayValue(telemetry?.batteryCondition)}',
                tone: telemetry?.batteryPercent == null
                    ? _CheckTone.unknown
                    : _freshnessTone(freshness),
              ),
              _overviewCard(
                icon: Icons.source_outlined,
                label: 'Telemetry origin',
                value: _originLabel(telemetry?.dataOrigin),
                detail:
                    'Last successful refresh ${_formatDateTime(_lastSuccessfulRefresh)}',
                tone: telemetry == null
                    ? _CheckTone.unknown
                    : _CheckTone.information,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _sectionTitle(
            'Sensor checks',
            'A missing value is unknown; it does not prove a sensor has failed.',
          ),
          const SizedBox(height: 12),
          _responsiveGrid(
            context,
            [
              _measurementCheck(
                title: 'Temperature sensor',
                icon: Icons.device_thermostat_outlined,
                value: telemetry?.temperatureC,
                unit: '°C',
                decimals: 1,
                freshness: freshness,
                suggestion:
                    'Confirm the collar is powered and positioned as intended. Refresh after new telemetry is received.',
              ),
              _measurementCheck(
                title: 'Heartbeat sensor',
                icon: Icons.favorite_border,
                value: telemetry?.heartbeatBpm,
                unit: 'BPM',
                freshness: freshness,
                suggestion:
                    'Check sensor placement and the collar’s telemetry feed. A missing heartbeat value is not a normal reading.',
              ),
              _measurementCheck(
                title: 'Movement sensor',
                icon: Icons.directions_walk_outlined,
                value: telemetry?.movementSteps,
                unit: 'steps',
                freshness: freshness,
                suggestion:
                    'Check collar fit and wait for a new backend reading. This page does not run a movement self-test.',
              ),
              _gpsCheck(telemetry, freshness),
              _batteryCheck(telemetry, freshness),
              _communicationCheck(telemetry, freshness),
              _controllerCheck(telemetry, freshness),
              _measurementCheck(
                title: 'Activity reading',
                icon: Icons.show_chart,
                value: telemetry?.activityPercent,
                unit: '%',
                decimals: 1,
                freshness: freshness,
                suggestion:
                    'Confirm fresh telemetry is arriving. Activity interpretation is not a hardware diagnosis.',
              ),
            ],
          ),
          const SizedBox(height: 24),
          _sectionTitle('Suggested troubleshooting sequence', null),
          const SizedBox(height: 12),
          _stepsPanel(freshness, telemetry),
        ],
      ),
    );
  }

  Widget _selectionPanel(FarmDashboard dashboard) {
    return _panel(
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 280,
            child: DropdownButtonFormField<int>(
              initialValue: _selectedAnimalId,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Animal',
                border: OutlineInputBorder(),
              ),
              items: dashboard.animals
                  .map(
                    (animal) => DropdownMenuItem(
                      value: animal.id,
                      child: Text(
                        '${animal.tagIdentifier}'
                        '${animal.name == null ? '' : ' · ${animal.name}'}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _selectAnimal,
            ),
          ),
          Text(
            _selectedCollar == null
                ? 'No collar is assigned to this animal'
                : 'Collar ${_selectedCollar!.deviceIdentifier ?? _selectedCollar!.id}'
                    '${_selectedCollar!.active ? '' : ' · inactive'}',
            style: const TextStyle(color: _muted),
          ),
        ],
      ),
    );
  }

  Widget _advisoryBanner() {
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
          Icon(Icons.info_outline, color: _green, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Checks are based on the latest telemetry returned by the backend. No live hardware test or sensor command is performed. Stale or missing data is reported as unknown, not as a confirmed device failure.',
              style: TextStyle(color: _ink, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String? subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: _muted)),
        ],
      ],
    );
  }

  Widget _responsiveGrid(BuildContext context, List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1050
            ? 3
            : constraints.maxWidth >= 620
                ? 2
                : 1;
        final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: children
              .map((child) => SizedBox(width: width, child: child))
              .toList(),
        );
      },
    );
  }

  Widget _overviewCard({
    required IconData icon,
    required String label,
    required String value,
    required String detail,
    required _CheckTone tone,
  }) {
    return _panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconBadge(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: _muted)),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: TextStyle(
                    color: _toneColor(tone),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _measurementCheck({
    required String title,
    required IconData icon,
    required num? value,
    required String unit,
    int decimals = 0,
    required String freshness,
    required String suggestion,
  }) {
    final present = value != null;
    final tone = _valueTone(present, freshness);
    final state = _valueState(present, freshness);
    final valueText = !present
        ? 'No value returned'
        : freshness == 'Current'
            ? '${_formatNumber(value, decimals)} $unit'
            : 'Last reported ${_formatNumber(value, decimals)} $unit · $freshness';
    final explanation = !present
        ? 'The latest telemetry record contains no value for this measurement.'
        : freshness == 'Current'
            ? 'A value was returned in the latest telemetry record; this is not a sensor self-test.'
            : 'A value exists, but it is not current enough to assess now.';

    return _checkCard(
      title: title,
      icon: icon,
      state: state,
      tone: tone,
      value: valueText,
      explanation: explanation,
      suggestion: suggestion,
    );
  }

  Widget _gpsCheck(Telemetry? telemetry, String freshness) {
    final rawStatus = telemetry?.gpsFixStatus;
    final fixed = _hasGpsFix(rawStatus);
    final hasCoordinates =
        telemetry?.gpsLatitude != null && telemetry?.gpsLongitude != null;
    final current = freshness == 'Current';
    final tone = !current
        ? _freshnessTone(freshness)
        : fixed && hasCoordinates
            ? _CheckTone.information
            : _CheckTone.unknown;
    final state = !current
        ? _valueState(telemetry != null, freshness)
        : fixed && hasCoordinates
            ? 'FIX REPORTED'
            : rawStatus == null
                ? 'UNKNOWN'
                : fixed
                    ? 'COORDINATES MISSING'
                    : 'NO FIX REPORTED';
    final coordinates = fixed && hasCoordinates && current
        ? '${telemetry!.gpsLatitude!.toStringAsFixed(5)}, '
            '${telemetry.gpsLongitude!.toStringAsFixed(5)}'
        : 'Location unavailable';
    return _checkCard(
      title: 'GPS location',
      icon: Icons.location_on_outlined,
      state: state,
      tone: tone,
      value: '$coordinates · status ${_displayValue(rawStatus)}',
      explanation: current
          ? 'No valid current fix is available unless both fix status and coordinates are present.'
          : 'GPS status cannot be assessed from stale or missing telemetry.',
      suggestion:
          'If location is needed, move the collar to an open area and allow time for a fix, then refresh. No fix alone does not prove hardware failure.',
    );
  }

  Widget _batteryCheck(Telemetry? telemetry, String freshness) {
    final value = telemetry?.batteryPercent;
    final present = value != null;
    final tone = _valueTone(present, freshness);
    final state = _valueState(present, freshness);
    final valueText = !present
        ? 'Battery percentage unavailable'
        : freshness == 'Current'
            ? '${value.toStringAsFixed(1)}% · ${_displayValue(telemetry?.batteryCondition)}'
            : 'Last reported ${value.toStringAsFixed(1)}% · $freshness';
    return _checkCard(
      title: 'Battery',
      icon: Icons.battery_5_bar_outlined,
      state: state,
      tone: tone,
      value: valueText,
      explanation:
          'Battery status is shown as reported. No charge threshold or battery diagnosis is applied here.',
      suggestion:
          'If the reading is missing or the backend condition indicates an issue, follow the collar’s device instructions and inspect its power source.',
    );
  }

  Widget _communicationCheck(Telemetry? telemetry, String freshness) {
    final raw = telemetry?.loraCommunicationStatus;
    final reported = _communicationStatus(telemetry, freshness);
    final tone = _communicationTone(telemetry, freshness);
    return _checkCard(
      title: 'LoRa communication',
      icon: Icons.wifi_tethering,
      state: reported.toUpperCase(),
      tone: tone,
      value: 'Backend status ${_displayValue(raw)} · '
          'RSSI ${telemetry?.loraRssiDbm?.toString() ?? 'unavailable'} dBm',
      explanation: freshness == 'Current'
          ? 'This is the communication status included in the latest telemetry; it is not an active network test.'
          : 'The last communication status is not a current connection check.',
      suggestion:
          'If a current status reports disconnection, check collar power, antenna placement, and gateway availability. Refresh before escalating.',
    );
  }

  Widget _controllerCheck(Telemetry? telemetry, String freshness) {
    final value = telemetry?.esp32Status;
    final present = value != null && value.trim().isNotEmpty;
    return _checkCard(
      title: 'Controller status',
      icon: Icons.memory_outlined,
      state: _valueState(present, freshness),
      tone: _valueTone(present, freshness),
      value: 'ESP32 status ${_displayValue(value)}',
      explanation:
          'The controller field is telemetry-reported; this page does not ping or diagnose the controller.',
      suggestion:
          'If the status is missing or indicates an error, verify the next telemetry record and use the manufacturer’s service procedure.',
    );
  }

  Widget _checkCard({
    required String title,
    required IconData icon,
    required String state,
    required _CheckTone tone,
    required String value,
    required String explanation,
    required String suggestion,
  }) {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(icon),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _statusPill(state, tone),
          const SizedBox(height: 10),
          Text(value, style: const TextStyle(color: _ink)),
          const SizedBox(height: 6),
          Text(
            explanation,
            style: const TextStyle(color: _muted, height: 1.35, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Text(
            'Suggested check',
            style: TextStyle(
              color: _toneColor(tone),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            suggestion,
            style: const TextStyle(color: _muted, height: 1.35, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _stepsPanel(String freshness, Telemetry? telemetry) {
    final steps = [
      if (telemetry == null || freshness != 'Current')
        'Confirm the collar is assigned to the intended animal and check that it is powered.',
      if (_communicationHasIssue(telemetry?.loraCommunicationStatus))
        'Check the collar antenna and gateway availability; then wait for a new telemetry record.',
      if (telemetry?.temperatureC == null ||
          telemetry?.heartbeatBpm == null ||
          telemetry?.movementSteps == null)
        'Review the missing measurement fields in the cards above. Missing values are unknown, not healthy or failed.',
      if (!_hasGpsFix(telemetry?.gpsFixStatus))
        'For a location fix, move the collar to an open area and refresh after it has time to acquire a signal.',
      'If readings remain missing or stale, record the collar ID and last reading time before contacting support.',
    ];

    return _panel(
      child: Column(
        children: [
          for (var index = 0; index < steps.length; index++)
            Padding(
              padding:
                  EdgeInsets.only(bottom: index == steps.length - 1 ? 0 : 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1EC),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      steps[index],
                      style: const TextStyle(color: _ink, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: child,
    );
  }

  Widget _iconBadge(IconData icon) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1EC),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, color: _green, size: 20),
    );
  }

  Widget _statusPill(String label, _CheckTone tone) {
    final color = _toneColor(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.35,
        ),
      ),
    );
  }
}

enum _CheckTone { information, attention, unknown }

Color _toneColor(_CheckTone tone) => switch (tone) {
      _CheckTone.information => _green,
      _CheckTone.attention => const Color(0xFF9A5A10),
      _CheckTone.unknown => _muted,
    };

_CheckTone _freshnessTone(String freshness) => switch (freshness) {
      'Current' => _CheckTone.information,
      'Stale' => _CheckTone.attention,
      _ => _CheckTone.unknown,
    };

_CheckTone _valueTone(bool present, String freshness) {
  if (!present) return _CheckTone.unknown;
  if (freshness == 'Stale') return _CheckTone.attention;
  return freshness == 'Current' ? _CheckTone.information : _CheckTone.unknown;
}

String _valueState(bool present, String freshness) {
  if (!present) return 'UNKNOWN';
  if (freshness == 'Stale') return 'STALE';
  if (freshness != 'Current') return 'UNKNOWN';
  return 'VALUE REPORTED';
}

String _freshnessOf(Telemetry? telemetry, int staleAfterSeconds) {
  if (telemetry == null) return 'No telemetry';
  final timestamp = telemetry.receivedAt ?? telemetry.measuredAt;
  if (timestamp == null) return 'Unknown';
  final age = DateTime.now().toUtc().difference(timestamp.toUtc());
  if (age.isNegative) return 'Unknown';
  if (age.inSeconds > staleAfterSeconds) return 'Stale';
  return 'Current';
}

String _communicationStatus(Telemetry? telemetry, String freshness) {
  if (telemetry == null || freshness != 'Current') {
    return freshness == 'Stale' ? 'Stale status' : 'Unknown';
  }
  final status = telemetry.loraCommunicationStatus?.trim();
  if (status == null || status.isEmpty) return 'Unknown';
  if (_communicationHasIssue(status)) return 'Check connection';
  final normalized = status.toUpperCase();
  if (normalized == 'CONNECTED' ||
      normalized == 'ONLINE' ||
      normalized == 'OK') {
    return 'Connected (reported)';
  }
  return 'Unknown · $status';
}

_CheckTone _communicationTone(Telemetry? telemetry, String freshness) {
  if (freshness == 'Stale') return _CheckTone.attention;
  final status = telemetry?.loraCommunicationStatus?.trim().toUpperCase();
  if (freshness != 'Current' || status == null || status.isEmpty) {
    return _CheckTone.unknown;
  }
  if (_communicationHasIssue(status)) {
    return _CheckTone.attention;
  }
  return status == 'CONNECTED' || status == 'ONLINE' || status == 'OK'
      ? _CheckTone.information
      : _CheckTone.unknown;
}

bool _communicationHasIssue(String? value) {
  final status = value?.toUpperCase() ?? '';
  return status.contains('FAIL') ||
      status.contains('ERROR') ||
      status.contains('LOST') ||
      status.contains('DISCONNECT');
}

bool _hasGpsFix(String? value) {
  const validStatuses = {
    'FIX',
    'FIXED',
    'VALID',
    'GPS_FIX',
    '3D_FIX',
    'FIX_2D',
    'FIX_3D',
  };
  return validStatuses.contains(value?.toUpperCase());
}

String _originLabel(String? value) => switch (value?.toUpperCase()) {
      'PHYSICAL' => 'Physical',
      'SIMULATED' => 'Simulated',
      _ => 'Unknown',
    };

String _displayValue(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? 'unavailable' : trimmed;
}

String _formatNumber(num? value, int decimals) {
  if (value == null) return 'Unavailable';
  return value is int ? value.toString() : value.toStringAsFixed(decimals);
}

String _formatDateTime(DateTime? value) {
  if (value == null) return 'unavailable';
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$month/$day/${local.year} $hour:$minute';
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFF9B3939) : _green;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: color))),
        ],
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: _muted),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}
