import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/smartcollar_api.dart';
import 'unity_dashboard_view.dart';

const _forest = Color(0xFF193D32);
const _green = Color(0xFF245C49);
const _ink = Color(0xFF26332B);
const _muted = Color(0xFF68756D);
const _line = Color(0xFFE5EAE5);

class CollarSimulationScreen extends StatefulWidget {
  const CollarSimulationScreen({
    required this.api,
    required this.onOpenDashboard,
    required this.onOpenScanners,
    required this.onOpenTroubleshooting,
    required this.onSignOut,
    this.userName,
    super.key,
  });

  final DashboardSource api;
  final VoidCallback onOpenDashboard;
  final VoidCallback onOpenScanners;
  final VoidCallback onOpenTroubleshooting;
  final VoidCallback onSignOut;
  final String? userName;

  @override
  State<CollarSimulationScreen> createState() => _CollarSimulationScreenState();
}

class _CollarSimulationScreenState extends State<CollarSimulationScreen> {
  List<Farm> _farms = const [];
  FarmDashboard? _dashboard;
  int? _selectedFarmId;
  int? _selectedAnimalId;
  bool _loading = true;
  String? _error;
  String _unityStatus = 'checking';
  String? _selectedComponent;
  String _viewMode = 'solid';
  bool _labelsVisible = true;
  bool _autoRotate = true;
  bool _paused = false;
  double _speed = 1;
  String? _unityMessage;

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
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final farms = _farms.isEmpty ? await widget.api.getFarms() : _farms;
      if (farms.isEmpty) {
        if (!mounted) return;
        setState(() {
          _farms = farms;
          _dashboard = null;
          _selectedFarmId = null;
          _selectedAnimalId = null;
          _loading = false;
        });
        return;
      }

      final chosenFarmId = farmId ?? _selectedFarmId ?? farms.first.id;
      final dashboard = await widget.api.getDashboard(chosenFarmId);
      final selectedAnimalId = dashboard.animals.any(
        (animal) => animal.id == _selectedAnimalId,
      )
          ? _selectedAnimalId
          : dashboard.animals.isEmpty
              ? null
              : dashboard.animals.first.id;

      if (!mounted) return;
      setState(() {
        _farms = farms;
        _dashboard = dashboard;
        _selectedFarmId = chosenFarmId;
        _selectedAnimalId = selectedAnimalId;
        _loading = false;
      });
      _sendSelection();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Farm and collar information could not be loaded: $error';
        _loading = false;
      });
    }
  }

  void _selectAnimal(int? animalId) {
    setState(() {
      _selectedAnimalId = animalId;
      _selectedComponent = null;
    });
    _sendSelection();
  }

  void _sendSelection() {
    if (_unityStatus != 'ready') return;
    final animal = _selectedAnimal;
    final collar = _selectedCollar;
    if (animal == null || collar == null) return;
    sendUnityCommand(
      'selection',
      payload: {
        'animalId': animal.id,
        'collarId': collar.id,
      },
    );

    final telemetry = collar.latestTelemetry;
    final origin = telemetry?.dataOrigin?.toUpperCase();
    if (telemetry != null && (origin == 'PHYSICAL' || origin == 'SIMULATED')) {
      sendUnityCommand(
        'telemetry',
        payload: {
          'animalId': animal.id,
          'collarId': collar.id,
          'dataOrigin': origin,
          'reading': {
            'measuredAt': telemetry.measuredAt?.toUtc().toIso8601String(),
            'temperatureC': telemetry.temperatureC,
            'activityPercent': telemetry.activityPercent,
            'movementState': telemetry.movementState,
          },
        },
      );
    }
  }

  void _onUnityStatus(String status) {
    if (!mounted) return;
    setState(() {
      if (const {'ready', 'loading', 'unavailable', 'checking'}
          .contains(status)) {
        _unityStatus = status;
        _unityMessage = null;
      } else {
        _unityStatus = 'error';
        _unityMessage = status;
      }
    });
    if (status == 'ready') _sendSelection();
  }

  void _setViewMode(String mode) {
    setState(() => _viewMode = mode);
    sendUnityCommand('viewMode', payload: {'mode': mode});
  }

  void _setLabelsVisible(bool visible) {
    setState(() => _labelsVisible = visible);
    sendUnityCommand('labels', payload: {'visible': visible});
  }

  void _setAutoRotate(bool enabled) {
    setState(() => _autoRotate = enabled);
    sendUnityCommand('autoRotate', payload: {'enabled': enabled});
  }

  void _setPaused(bool paused) {
    setState(() => _paused = paused);
    sendUnityCommand('simulationPause', payload: {'paused': paused});
  }

  void _setSpeed(double speed) {
    setState(() => _speed = speed);
    sendUnityCommand('simulationSpeed', payload: {'speed': speed});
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
              Icons.view_in_ar,
              'Collar Simulation',
              selected: true,
              onTap: () => Navigator.of(context).maybePop(),
            ),
            _navigationItem(
              Icons.sensors_outlined,
              'Sensor Scanners',
              onTap: widget.onOpenScanners,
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
    final farmName = _dashboard?.farm.name ?? 'Farm overview';
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 28,
        vertical: 16,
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
                  'Collar Live Simulation',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(farmName, style: const TextStyle(color: _muted)),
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
                onChanged: _loading
                    ? null
                    : (farmId) {
                        if (farmId != null) _loadDashboard(farmId: farmId);
                      },
              ),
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
          constraints: const BoxConstraints(maxWidth: 460),
          child: _Notice(
            icon: Icons.cloud_off_outlined,
            title: 'Simulation data unavailable',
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
        child: _Notice(
          icon: Icons.agriculture_outlined,
          title: 'No farms found',
          message: 'Your account does not have a farm available to monitor.',
        ),
      );
    }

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
                      'Interactive collar model',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: _ink,
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Explore the Unity collar model and its demonstration controls.',
                      style: TextStyle(color: _muted),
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
            _InlineNotice(message: _error!),
          ],
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 900;
              final viewer = _modelViewer();
              final status = _statusPanel();
              if (stack) {
                return Column(
                  children: [
                    viewer,
                    const SizedBox(height: 16),
                    status,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: viewer),
                  const SizedBox(width: 16),
                  Expanded(flex: 3, child: status),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _dataIntegrityNote(),
        ],
      ),
    );
  }

  Widget _modelViewer() {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: const Color(0xFF111816),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: SizedBox(
        height: 540,
        child: Column(
          children: [
            _modelToolbar(),
            Expanded(
              child: UnityDashboardView(
                onStatusChanged: _onUnityStatus,
                onComponentSelected: (name) {
                  if (mounted) setState(() => _selectedComponent = name);
                },
              ),
            ),
            _playbackBar(),
          ],
        ),
      ),
    );
  }

  Widget _modelToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: const BoxDecoration(
        color: Color(0xFF19211E),
        border: Border(bottom: BorderSide(color: Color(0xFF35413B))),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          Wrap(
            spacing: 4,
            children: [
              _modeButton('solid', 'Solid'),
              _modeButton('transparent', 'Transparent'),
              _modeButton('exploded', 'Exploded'),
            ],
          ),
          Wrap(
            spacing: 4,
            children: [
              _toolbarToggle(
                icon: Icons.label_outline,
                tooltip: 'Toggle component labels',
                value: _labelsVisible,
                onChanged: _setLabelsVisible,
              ),
              _toolbarToggle(
                icon: Icons.screen_rotation_alt,
                tooltip: 'Toggle auto-rotate',
                value: _autoRotate,
                onChanged: _setAutoRotate,
              ),
              IconButton(
                tooltip: 'Zoom out',
                onPressed: _canControlModel
                    ? () => sendUnityCommand(
                          'camera',
                          payload: {'action': 'zoomOut'},
                        )
                    : null,
                icon: const Icon(Icons.zoom_out),
              ),
              IconButton(
                tooltip: 'Zoom in',
                onPressed: _canControlModel
                    ? () => sendUnityCommand(
                          'camera',
                          payload: {'action': 'zoomIn'},
                        )
                    : null,
                icon: const Icon(Icons.zoom_in),
              ),
              IconButton(
                tooltip: 'Reset camera',
                onPressed: _canControlModel
                    ? () => sendUnityCommand(
                          'camera',
                          payload: {'action': 'reset'},
                        )
                    : null,
                icon: const Icon(Icons.center_focus_strong),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool get _canControlModel => _unityStatus == 'ready';

  Widget _modeButton(String mode, String label) {
    final selected = _viewMode == mode;
    return TextButton(
      onPressed: _canControlModel ? () => _setViewMode(mode) : null,
      style: TextButton.styleFrom(
        foregroundColor: selected ? Colors.white : Colors.white70,
        backgroundColor: selected ? _green : Colors.transparent,
        visualDensity: VisualDensity.compact,
      ),
      child: Text(label),
    );
  }

  Widget _toolbarToggle({
    required IconData icon,
    required String tooltip,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: _canControlModel ? () => onChanged(!value) : null,
        color: value ? const Color(0xFF80BFA0) : Colors.white70,
        icon: Icon(icon),
      ),
    );
  }

  Widget _playbackBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
      decoration: const BoxDecoration(
        color: Color(0xFF19211E),
        border: Border(top: BorderSide(color: Color(0xFF35413B))),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: _paused ? 'Resume simulation' : 'Pause simulation',
                onPressed: _canControlModel ? () => _setPaused(!_paused) : null,
                icon: Icon(
                  _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  color: Colors.white,
                ),
              ),
              const Text('Demo speed', style: TextStyle(color: Colors.white70)),
            ],
          ),
          SizedBox(
            width: 105,
            child: DropdownButton<double>(
              value: _speed,
              isExpanded: true,
              dropdownColor: const Color(0xFF19211E),
              style: const TextStyle(color: Colors.white),
              items: const <double>[0.25, 0.5, 1, 2, 4]
                  .map(
                    (speed) => DropdownMenuItem(
                      value: speed,
                      child: Text('${speed}x'),
                    ),
                  )
                  .toList(),
              onChanged: _canControlModel
                  ? (speed) {
                      if (speed != null) _setSpeed(speed);
                    }
                  : null,
            ),
          ),
          SizedBox(
            width: 164,
            child: Row(
              children: [
                Icon(
                  _canControlModel ? Icons.circle : Icons.info_outline,
                  size: 10,
                  color: _canControlModel
                      ? const Color(0xFF75C995)
                      : const Color(0xFFF2C46D),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _canControlModel
                        ? 'Unity model ready'
                        : _unityStatus == 'unavailable'
                            ? 'Model export unavailable'
                            : 'Waiting for Unity model',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusPanel() {
    final dashboard = _dashboard;
    final collar = _selectedCollar;
    final telemetry = collar?.latestTelemetry;
    final animalOptions = dashboard?.animals ?? const <Animal>[];
    final freshness = _freshnessLabel(
      telemetry,
      dashboard?.telemetryStaleAfterSeconds ?? 0,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Selected collar',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusPill(
                  label: _unityStatus == 'ready' ? 'UNITY READY' : 'MODEL DEMO',
                  color: _unityStatus == 'ready'
                      ? _green
                      : const Color(0xFF8A6821),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (animalOptions.isEmpty)
              const _InlineNotice(
                  message: 'No registered animals are available.')
            else
              DropdownButtonFormField<int>(
                initialValue: _selectedAnimalId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Animal',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: animalOptions
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(
                          '${item.tagIdentifier}${item.name == null ? '' : ' · ${item.name}'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) => _selectAnimal(id),
              ),
            const SizedBox(height: 12),
            _InfoRow(
              label: 'Collar ID',
              value: collar?.deviceIdentifier ??
                  collar?.name ??
                  (collar == null ? 'Unavailable' : 'Collar ${collar.id}'),
            ),
            _InfoRow(
              label: 'Communication',
              value: _communicationLabel(telemetry?.loraCommunicationStatus),
            ),
            _InfoRow(
              label: 'Telemetry source',
              value: _originLabel(telemetry?.dataOrigin),
            ),
            _InfoRow(label: 'Data freshness', value: freshness),
            if (_unityMessage != null) ...[
              const SizedBox(height: 10),
              _InlineNotice(message: _unityMessage!),
            ],
            const SizedBox(height: 16),
            const Text(
              'BACKEND TELEMETRY',
              style: TextStyle(
                color: _muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            _ReadingTile(
              icon: Icons.device_thermostat_outlined,
              label: 'Temperature',
              value: _readingValue(
                telemetry?.temperatureC == null,
                freshness,
                telemetry?.temperatureC == null
                    ? null
                    : '${telemetry!.temperatureC!.toStringAsFixed(1)} °C',
              ),
              isUnknown:
                  telemetry?.temperatureC == null || freshness != 'Current',
            ),
            _ReadingTile(
              icon: Icons.favorite_border,
              label: 'Heartbeat',
              value: _readingValue(
                telemetry?.heartbeatBpm == null,
                freshness,
                telemetry?.heartbeatBpm == null
                    ? null
                    : '${telemetry!.heartbeatBpm} BPM',
              ),
              isUnknown:
                  telemetry?.heartbeatBpm == null || freshness != 'Current',
            ),
            _ReadingTile(
              icon: Icons.directions_walk_outlined,
              label: 'Movement',
              value: _readingValue(
                telemetry?.movementSteps == null,
                freshness,
                telemetry?.movementSteps == null
                    ? null
                    : '${telemetry!.movementSteps} steps',
              ),
              isUnknown:
                  telemetry?.movementSteps == null || freshness != 'Current',
            ),
            _InfoRow(
              label: 'GPS',
              value: freshness == 'Current'
                  ? _gpsLabel(telemetry)
                  : telemetry == null
                      ? 'Unavailable'
                      : 'UNKNOWN · $freshness',
            ),
            if (_selectedComponent != null) ...[
              const SizedBox(height: 14),
              const Divider(),
              _InfoRow(
                  label: 'Selected model part', value: _selectedComponent!),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loading
                  ? null
                  : () => _loadDashboard(farmId: _selectedFarmId),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh backend data'),
            ),
          ],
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
              'Unity runs a local demonstration simulation. Values in the telemetry panel come from the authenticated backend; missing or stale readings are shown as unavailable or unknown.',
              style: TextStyle(color: _ink, height: 1.4),
            ),
          ),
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
  if (staleAfterSeconds <= 0 || age.inSeconds > staleAfterSeconds) {
    return 'Stale · unknown';
  }
  return 'Current';
}

String _readingValue(bool unavailable, String freshness, String? value) {
  if (unavailable) return 'Unavailable';
  return freshness == 'Current' ? value! : 'UNKNOWN';
}

String _originLabel(String? origin) => switch (origin?.toUpperCase()) {
      'PHYSICAL' => 'Physical',
      'SIMULATED' => 'Simulated',
      null || '' => 'Unknown',
      _ => 'Unknown',
    };

String _gpsLabel(Telemetry? telemetry) {
  final status = telemetry?.gpsFixStatus?.toUpperCase();
  final latitude = telemetry?.gpsLatitude;
  final longitude = telemetry?.gpsLongitude;
  const validStatuses = {
    'FIX',
    'FIXED',
    'VALID',
    'GPS_FIX',
    '3D_FIX',
    'FIX_2D',
    'FIX_3D',
  };
  if (latitude == null ||
      longitude == null ||
      !validStatuses.contains(status)) {
    return 'Unavailable${status == null ? '' : ' · $status'}';
  }
  return '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(label, style: const TextStyle(color: _muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingTile extends StatelessWidget {
  const _ReadingTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.isUnknown,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isUnknown;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9F7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: _green),
          const SizedBox(width: 9),
          Expanded(
            child: Text(label, style: const TextStyle(color: _muted)),
          ),
          Text(
            value,
            style: TextStyle(
              color: isUnknown ? _muted : _ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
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
        Icon(icon, size: 38, color: _muted),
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
  const _InlineNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF5E9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFEBDDCA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF8A6821), size: 19),
          const SizedBox(width: 9),
          Expanded(child: Text(message, style: const TextStyle(color: _ink))),
        ],
      ),
    );
  }
}
