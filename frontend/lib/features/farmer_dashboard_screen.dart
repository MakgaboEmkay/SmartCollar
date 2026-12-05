import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/smartcollar_api.dart';
import 'telemetry_chart.dart';

const _forest = Color(0xFF245C49);
const _ink = Color(0xFF26332B);
const _muted = Color(0xFF68756D);
const _line = Color(0xFFE5EAE5);

enum HistoryRange {
  day('24 hours', Duration(hours: 24)),
  week('7 days', Duration(days: 7)),
  month('30 days', Duration(days: 30));

  const HistoryRange(this.label, this.duration);
  final String label;
  final Duration duration;
}

class FarmerDashboardScreen extends StatefulWidget {
  const FarmerDashboardScreen({
    required this.api,
    required this.onSignOut,
    this.onOpenSimulation,
    this.onOpenScanners,
    this.onOpenTroubleshooting,
    this.userName,
    super.key,
  });

  final DashboardSource api;
  final VoidCallback onSignOut;
  final VoidCallback? onOpenSimulation;
  final VoidCallback? onOpenScanners;
  final VoidCallback? onOpenTroubleshooting;
  final String? userName;

  @override
  State<FarmerDashboardScreen> createState() => _FarmerDashboardScreenState();
}

class _FarmerDashboardScreenState extends State<FarmerDashboardScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchController = TextEditingController();
  final _herdKey = GlobalKey();
  final _alertsKey = GlobalKey();
  final _historyKey = GlobalKey();

  List<Farm> _farms = const [];
  FarmDashboard? _dashboard;
  List<MlAssessment> _assessments = const [];
  List<Telemetry> _history = const [];
  int _historyTotalElements = 0;
  int? _selectedFarmId;
  int? _selectedAnimalId;
  HistoryRange _historyRange = HistoryRange.day;
  bool _loadingDashboard = true;
  bool _loadingMl = false;
  bool _loadingHistory = false;
  String? _dashboardError;
  String? _mlError;
  String? _historyError;
  int _selectionVersion = 0;
  int _activeNav = 0;

  FarmDashboard? get _snapshot => _dashboard;

  Animal? get _selectedAnimal {
    final animals = _snapshot?.animals ?? const <Animal>[];
    for (final animal in animals) {
      if (animal.id == _selectedAnimalId) return animal;
    }
    return null;
  }

  CollarReading? get _selectedCollar {
    final animalId = _selectedAnimalId;
    if (animalId == null) return null;
    final collars = (_snapshot?.collars ?? const <CollarReading>[])
        .where((collar) => collar.animalId == animalId)
        .toList()
      ..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return (b.lastSeenAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(
          a.lastSeenAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        );
      });
    return collars.isEmpty ? null : collars.first;
  }

  MlAssessment? _assessmentFor(int animalId) {
    final matches = _assessments
        .where((item) => item.animalId == animalId)
        .toList()
      ..sort(
        (a, b) =>
            (b.assessedAt ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
          a.assessedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );
    return matches.isEmpty ? null : matches.first;
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard({int? farmId}) async {
    setState(() {
      _loadingDashboard = true;
      _dashboardError = null;
    });
    try {
      final farms = await widget.api.getFarms();
      if (farms.isEmpty) {
        if (!mounted) return;
        setState(() {
          _farms = farms;
          _dashboard = null;
          _selectedFarmId = null;
          _selectedAnimalId = null;
          _loadingDashboard = false;
        });
        return;
      }

      final preferredFarmId = farmId ?? _selectedFarmId;
      final farm =
          farms.where((item) => item.id == preferredFarmId).firstOrNull ??
              farms.first;
      final snapshot = await widget.api.getDashboard(farm.id);
      final selectedAnimalId =
          snapshot.animals.any((animal) => animal.id == _selectedAnimalId)
              ? _selectedAnimalId
              : snapshot.animals.firstOrNull?.id;

      if (!mounted) return;
      setState(() {
        _farms = farms;
        _selectedFarmId = farm.id;
        _dashboard = snapshot;
        _selectedAnimalId = selectedAnimalId;
        _assessments = const [];
        _history = const [];
        _historyTotalElements = 0;
        _loadingDashboard = false;
      });

      await Future.wait([
        _loadAssessments(farm.id),
        _loadSelectedAnimalHistory(),
      ]);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _dashboardError = error.message;
        _loadingDashboard = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _dashboardError =
            'Unable to load farm data. Check your connection and try again.';
        _loadingDashboard = false;
      });
    }
  }

  Future<void> _loadAssessments(int farmId) async {
    setState(() {
      _loadingMl = true;
      _mlError = null;
    });
    try {
      final result = await widget.api.getMlAssessments(farmId);
      if (!mounted || farmId != _selectedFarmId) return;
      setState(() => _assessments = result);
    } on ApiException catch (error) {
      if (mounted && farmId == _selectedFarmId) {
        setState(() => _mlError = error.message);
      }
    } on Exception {
      if (mounted && farmId == _selectedFarmId) {
        setState(() => _mlError = 'ML assessments are currently unavailable.');
      }
    } finally {
      if (mounted && farmId == _selectedFarmId) {
        setState(() => _loadingMl = false);
      }
    }
  }

  Future<void> _loadSelectedAnimalHistory() async {
    final version = ++_selectionVersion;
    final snapshot = _snapshot;
    final collar = _selectedCollar;
    final farmId = _selectedFarmId;
    if (snapshot == null || collar == null || farmId == null) {
      setState(() {
        _history = const [];
        _historyTotalElements = 0;
        _historyError = null;
        _loadingHistory = false;
      });
      return;
    }

    setState(() {
      _loadingHistory = true;
      _historyError = null;
      _history = const [];
      _historyTotalElements = 0;
    });
    final now = DateTime.now().toUtc();
    try {
      final page = await widget.api.getTelemetryHistory(
        farmId: farmId,
        collarId: collar.id,
        from: now.subtract(_historyRange.duration),
        to: now,
      );
      if (!mounted || version != _selectionVersion) return;
      final sorted = page.content.toList()
        ..sort(
          (a, b) => (a.measuredAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(
            b.measuredAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          ),
        );
      setState(() {
        _history = sorted;
        _historyTotalElements = page.totalElements;
      });
    } on ApiException catch (error) {
      if (mounted && version == _selectionVersion) {
        setState(() => _historyError = error.message);
      }
    } on Exception {
      if (mounted && version == _selectionVersion) {
        setState(
          () => _historyError = 'Telemetry history could not be loaded.',
        );
      }
    } finally {
      if (mounted && version == _selectionVersion) {
        setState(() => _loadingHistory = false);
      }
    }
  }

  void _selectAnimal(int? animalId) {
    if (animalId == null || animalId == _selectedAnimalId) return;
    setState(() => _selectedAnimalId = animalId);
    _loadSelectedAnimalHistory();
  }

  Future<void> _selectFarm(int? farmId) async {
    if (farmId == null || farmId == _selectedFarmId) return;
    await _loadDashboard(farmId: farmId);
  }

  Future<void> _changeRange(HistoryRange? range) async {
    if (range == null || range == _historyRange) return;
    setState(() => _historyRange = range);
    await _loadSelectedAnimalHistory();
  }

  void _jumpTo(int index, GlobalKey key) {
    setState(() => _activeNav = index);
    Navigator.of(context).maybePop();
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 1000;
        return Scaffold(
          key: _scaffoldKey,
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
      color: const Color(0xFF193D32),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SmartCollar',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'LIVESTOCK MONITORING',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFB7CCC0),
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 34),
            const Padding(
              padding: EdgeInsets.only(left: 12, bottom: 10),
              child: Text(
                'FARM',
                style: TextStyle(
                  color: Color(0xFFA8BEB2),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            _navItem(0, Icons.dashboard_outlined, 'Overview', null),
            _navItem(
              4,
              Icons.view_in_ar_outlined,
              'Collar Simulation',
              null,
              onTap: widget.onOpenSimulation,
            ),
            _navItem(
              5,
              Icons.sensors_outlined,
              'Sensor Scanners',
              null,
              onTap: widget.onOpenScanners,
            ),
            _navItem(
              6,
              Icons.build_outlined,
              'Collar Troubleshooting',
              null,
              onTap: widget.onOpenTroubleshooting,
            ),
            _navItem(1, Icons.pets_outlined, 'Monitored herd', _herdKey),
            _navItem(2, Icons.notifications_none, 'Herd Guardian', _alertsKey),
            _navItem(3, Icons.show_chart, 'Telemetry history', _historyKey),
            const Spacer(),
            const Divider(color: Color(0xFF426154)),
            ListTile(
              dense: true,
              leading:
                  const Icon(Icons.settings_outlined, color: Colors.white70),
              title: const Text(
                'Settings',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Settings are managed by your SmartCollar account.',
                  ),
                ),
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

  Widget _navItem(
    int index,
    IconData icon,
    String label,
    GlobalKey? key, {
    VoidCallback? onTap,
  }) {
    final selected = _activeNav == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        selected: selected,
        selectedTileColor: const Color(0xFF315847),
        leading: Icon(icon, color: selected ? Colors.white : Colors.white70),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        onTap: onTap ??
            () {
              if (key == null) {
                Navigator.of(context).maybePop();
                setState(() => _activeNav = index);
              } else {
                _jumpTo(index, key);
              }
            },
      ),
    );
  }

  Widget _header(bool compact) {
    final title = _snapshot?.farm.name ?? 'Farmer Dashboard';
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
          if (compact)
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FARMER DASHBOARD',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (!compact) ...[
            SizedBox(
              width: 240,
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Search animal or tag',
                  prefixIcon: Icon(Icons.search, size: 19),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
          if (_farms.isNotEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 130 : 180),
              child: DropdownButton<int>(
                isExpanded: true,
                value: _farms.any((farm) => farm.id == _selectedFarmId)
                    ? _selectedFarmId
                    : null,
                hint: const Text('Select farm'),
                items: _farms
                    .map(
                      (farm) => DropdownMenuItem(
                        value: farm.id,
                        child: Text(farm.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _loadingDashboard ? null : _selectFarm,
              ),
            ),
          if (!compact &&
              MediaQuery.sizeOf(context).width >= 1280 &&
              _dashboard != null &&
              _dashboardError == null) ...[
            const SizedBox(width: 14),
            const Row(
              children: [
                Icon(Icons.circle, size: 9, color: Color(0xFF3B8A62)),
                SizedBox(width: 6),
                Text(
                  'API connected',
                  style: TextStyle(color: _forest, fontSize: 12),
                ),
              ],
            ),
          ],
          const SizedBox(width: 8),
          if (!compact)
            CircleAvatar(
              backgroundColor: const Color(0xFFE8F0E9),
              child: Text(
                (widget.userName?.trim().isNotEmpty ?? false)
                    ? widget.userName!.trim()[0].toUpperCase()
                    : 'F',
                style: const TextStyle(
                  color: _forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Refresh dashboard',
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
          constraints: const BoxConstraints(maxWidth: 420),
          child: _EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Dashboard unavailable',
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
          message: 'Your account does not have a farm available to monitor.',
        ),
      );
    }
    final snapshot = _snapshot;
    if (snapshot == null) return const SizedBox.shrink();
    final selected = _selectedAnimal;
    final collar = _selectedCollar;
    final telemetry = collar?.latestTelemetry;
    final filteredAnimals = snapshot.animals.where((animal) {
      final query = _searchController.text.trim().toLowerCase();
      if (query.isEmpty) return true;
      return animal.tagIdentifier.toLowerCase().contains(query) ||
          (animal.name?.toLowerCase().contains(query) ?? false);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _loadDashboard(farmId: _selectedFarmId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 28,
          22,
          compact ? 14 : 28,
          34,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Herd at a glance',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(color: _ink, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Persisted collar readings, monitoring alerts and assessments.',
                      style: TextStyle(color: _muted),
                    ),
                    if (snapshot.generatedAt != null)
                      Text(
                        'Snapshot ${_formatDateTime(snapshot.generatedAt)}',
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                  ],
                ),
              ),
              if (_loadingDashboard)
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
          const SizedBox(height: 20),
          _metricCards(snapshot, selected, collar, telemetry, compact),
          const SizedBox(height: 14),
          _selectedAnimalDetails(snapshot, selected, collar, telemetry),
          const SizedBox(height: 24),
          Container(key: _herdKey),
          _sectionTitle(
            title: 'Monitored herd',
            subtitle: '${snapshot.animals.length} registered animals',
            trailing: SizedBox(
              width: 230,
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Search herd',
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _herdTable(snapshot, filteredAnimals),
          const SizedBox(height: 26),
          Container(key: _historyKey),
          _sectionTitle(
            title: 'Animal history',
            subtitle: 'Select an animal to view its recorded telemetry.',
            trailing: _animalSelector(snapshot),
          ),
          const SizedBox(height: 12),
          _historyAndInsights(snapshot, compact),
          const SizedBox(height: 26),
          Container(key: _alertsKey),
          _sectionTitle(
            title: 'Herd Guardian alerts',
            subtitle: 'Persisted active alerts across the farm.',
            trailing: _alertsSummary(snapshot),
          ),
          const SizedBox(height: 12),
          _alertsPanel(snapshot, compact),
          const SizedBox(height: 24),
          _deviceDetails(telemetry, collar),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Data shown is retrieved from the authenticated SmartCollar API.',
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: _muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCards(
    FarmDashboard snapshot,
    Animal? animal,
    CollarReading? collar,
    Telemetry? telemetry,
    bool compact,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final count = width < 560
        ? 1
        : width < 900
            ? 2
            : 4;
    final spacing = 12.0;
    final tileWidth =
        (width - (compact ? 28 : 304) - spacing * (count - 1)) / count;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        _MetricCard(
          width: tileWidth,
          icon: Icons.pets_outlined,
          label: 'SELECTED ANIMAL',
          value: animal?.tagIdentifier ?? 'Unavailable',
          detail:
              collar?.name ?? collar?.deviceIdentifier ?? 'No assigned collar',
          color: const Color(0xFF245C49),
        ),
        _MetricCard(
          width: tileWidth,
          icon: Icons.thermostat,
          label: 'TEMPERATURE',
          value: telemetry?.temperatureC == null
              ? 'Unavailable'
              : '${telemetry!.temperatureC!.toStringAsFixed(1)} °C',
          detail: _freshnessLabel(
            telemetry,
            snapshot.telemetryStaleAfterSeconds,
          ),
          color: const Color(0xFFB8693C),
        ),
        _MetricCard(
          width: tileWidth,
          icon: Icons.favorite_border,
          label: 'HEARTBEAT',
          value: telemetry?.heartbeatBpm == null
              ? 'Unavailable'
              : '${telemetry!.heartbeatBpm} BPM',
          detail: _freshnessLabel(
            telemetry,
            snapshot.telemetryStaleAfterSeconds,
          ),
          color: const Color(0xFFB34F5E),
        ),
        _MetricCard(
          width: tileWidth,
          icon: Icons.directions_walk,
          label: 'MOVEMENT',
          value: telemetry?.movementSteps == null
              ? 'Unavailable'
              : '${telemetry!.movementSteps} steps',
          detail: _freshnessLabel(
            telemetry,
            snapshot.telemetryStaleAfterSeconds,
          ),
          color: const Color(0xFF557B9B),
        ),
      ],
    );
  }

  Widget _selectedAnimalDetails(
    FarmDashboard snapshot,
    Animal? animal,
    CollarReading? collar,
    Telemetry? telemetry,
  ) {
    final assessment = animal == null ? null : _assessmentFor(animal.id);
    final alert = snapshot.activeAlerts
        .where((item) => item.animalId == animal?.id)
        .firstOrNull;
    final status = _monitoringStatus(
      telemetry,
      snapshot.telemetryStaleAfterSeconds,
      alert,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 14,
          spacing: 18,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _DetailItem(
              icon: Icons.monitor_heart_outlined,
              title: 'Monitoring status',
              value: status,
              tint: status == 'Attention' ? const Color(0xFFB64E4E) : _forest,
            ),
            _DetailItem(
              icon: Icons.access_time,
              title: 'Last reading',
              value: _formatDateTime(
                telemetry?.measuredAt ?? telemetry?.receivedAt,
              ),
            ),
            _DetailItem(
              icon: Icons.location_on_outlined,
              title: 'GPS location',
              value: _gpsLabel(telemetry),
            ),
            _DetailItem(
              icon: Icons.insights_outlined,
              title: 'Latest ML assessment',
              value: _assessmentLabel(assessment),
            ),
            _DetailItem(
              icon: Icons.device_hub_outlined,
              title: 'Collar',
              value: collar?.deviceIdentifier ?? collar?.name ?? 'Unavailable',
            ),
          ],
        ),
      ),
    );
  }

  Widget _herdTable(FarmDashboard snapshot, List<Animal> animals) {
    if (animals.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(26),
          child: _EmptyState(
            icon: Icons.search_off,
            title: 'No matching animals',
            message: 'Change the search text to see registered herd members.',
          ),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 46,
          dataRowMinHeight: 60,
          dataRowMaxHeight: 68,
          columnSpacing: 24,
          columns: const [
            DataColumn(label: Text('ANIMAL / TAG')),
            DataColumn(label: Text('COLLAR ID')),
            DataColumn(label: Text('TEMP')),
            DataColumn(label: Text('HEARTBEAT')),
            DataColumn(label: Text('MOVEMENT')),
            DataColumn(label: Text('DATA ORIGIN')),
            DataColumn(label: Text('LATEST ANALYSIS')),
            DataColumn(label: Text('RISK / STATUS')),
            DataColumn(label: Text('LAST UPDATE')),
          ],
          rows: animals.map((animal) {
            final collar = _collarFor(snapshot, animal.id);
            final reading = collar?.latestTelemetry;
            final alert = snapshot.activeAlerts
                .where((item) => item.animalId == animal.id)
                .firstOrNull;
            final assessment = _assessmentFor(animal.id);
            final selected = animal.id == _selectedAnimalId;
            return DataRow(
              selected: selected,
              onSelectChanged: (_) => _selectAnimal(animal.id),
              cells: [
                DataCell(_AnimalCell(animal: animal)),
                DataCell(
                  Text(
                    collar?.deviceIdentifier ?? collar?.name ?? 'Unavailable',
                  ),
                ),
                DataCell(Text(_temperatureLabel(reading?.temperatureC))),
                DataCell(
                  Text(
                    reading?.heartbeatBpm == null
                        ? 'Unavailable'
                        : '${reading!.heartbeatBpm} BPM',
                  ),
                ),
                DataCell(
                  Text(
                    reading?.movementSteps == null
                        ? 'Unavailable'
                        : '${reading!.movementSteps} steps',
                  ),
                ),
                DataCell(Text(_originLabel(reading?.dataOrigin))),
                DataCell(
                  SizedBox(
                    width: 190,
                    child: Text(
                      _analysisSummary(assessment),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  _StatusChip(
                    label: _riskLabel(assessment, alert, reading, snapshot),
                    alert: alert != null,
                  ),
                ),
                DataCell(
                  Text(
                    _formatDateTime(reading?.measuredAt ?? reading?.receivedAt),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _animalSelector(FarmDashboard snapshot) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 230),
      child: DropdownButtonFormField<int>(
        initialValue:
            snapshot.animals.any((item) => item.id == _selectedAnimalId)
                ? _selectedAnimalId
                : null,
        decoration: const InputDecoration(
          labelText: 'Selected animal',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        items: snapshot.animals
            .map(
              (animal) => DropdownMenuItem(
                value: animal.id,
                child: Text(
                  animal.tagIdentifier,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: _selectAnimal,
      ),
    );
  }

  Widget _historyAndInsights(FarmDashboard snapshot, bool compact) {
    final history = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Telemetry history',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                DropdownButton<HistoryRange>(
                  value: _historyRange,
                  underline: const SizedBox.shrink(),
                  items: HistoryRange.values
                      .map(
                        (range) => DropdownMenuItem(
                          value: range,
                          child: Text(range.label),
                        ),
                      )
                      .toList(),
                  onChanged: _loadingHistory ? null : _changeRange,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _selectedAnimal == null
                  ? 'No selected animal'
                  : 'Animal ${_selectedAnimal!.tagIdentifier} · '
                      '${_historyTotalElements > _history.length ? 'Showing ${_history.length} of $_historyTotalElements readings' : '${_history.length} readings'}',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
            if (_loadingHistory)
              const Padding(
                padding: EdgeInsets.only(top: 18),
                child: LinearProgressIndicator(),
              )
            else if (_historyError != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _InlineNotice(message: _historyError!, isError: true),
              )
            else ...[
              const SizedBox(height: 16),
              TelemetryTrend(
                title: 'Temperature',
                unit: '°C',
                color: const Color(0xFFB8693C),
                readings: _history,
                valueFor: (item) => item.temperatureC,
              ),
              const SizedBox(height: 10),
              TelemetryTrend(
                title: 'Heartbeat',
                unit: 'BPM',
                color: const Color(0xFFB34F5E),
                readings: _history,
                valueFor: (item) => item.heartbeatBpm,
              ),
              const SizedBox(height: 10),
              TelemetryTrend(
                title: 'Movement',
                unit: 'steps',
                color: const Color(0xFF557B9B),
                readings: _history,
                valueFor: (item) => item.movementSteps,
              ),
            ],
          ],
        ),
      ),
    );
    final insightPanels = Column(
      children: [_mlPanel(), const SizedBox(height: 12), _alertPanel(snapshot)],
    );
    if (compact) {
      return Column(
        children: [history, const SizedBox(height: 12), insightPanels],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: history),
        const SizedBox(width: 14),
        Expanded(flex: 2, child: insightPanels),
      ],
    );
  }

  Widget _mlPanel() {
    final animal = _selectedAnimal;
    final assessment = animal == null ? null : _assessmentFor(animal.id);
    final completed = assessment?.status.toUpperCase() == 'COMPLETED';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.auto_graph, color: _forest),
                SizedBox(width: 9),
                Text(
                  'SmartInsights · ML',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loadingMl)
              const LinearProgressIndicator()
            else if (_mlError != null)
              _InlineNotice(message: _mlError!, isError: true)
            else if (!completed)
              const Text(
                'ML assessment unavailable for this animal.',
                style: TextStyle(color: _muted),
              )
            else ...[
              Text(
                assessment!.riskCategory ?? 'Assessment completed',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              if (assessment.anomalyScore != null)
                Text('Anomaly score: ${assessment.anomalyScore}'),
              if (assessment.modelVersion != null)
                Text('Model: ${assessment.modelVersion}'),
              if (assessment.explanation?.isNotEmpty ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(assessment.explanation!),
                ),
              const SizedBox(height: 8),
              Text(
                'Source: ${assessment.dataOrigin ?? 'Unavailable'} · '
                'Assessed ${_formatDateTime(assessment.assessedAt)}',
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
              if (assessment.trainingDatasetVersion != null)
                Text(
                  'Training dataset: ${assessment.trainingDatasetVersion}'
                  '${assessment.trainingSampleCount == null ? '' : ' · ${assessment.trainingSampleCount} samples'}',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              const SizedBox(height: 6),
              const Text(
                'Anomaly assessment is not a veterinary diagnosis.',
                style: TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _alertPanel(FarmDashboard snapshot) {
    final latest = snapshot.activeAlerts
        .where((item) => item.animalId == _selectedAnimalId)
        .firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.notification_important_outlined,
                  color: _forest,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Selected animal alert',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (latest != null)
                  TextButton(
                    onPressed: () => _inspectAlert(snapshot.farm.id, latest),
                    child: const Text('Inspect'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (latest == null)
              const Text(
                'No active persisted alert for the selected animal.',
                style: TextStyle(color: _muted),
              )
            else ...[
              _StatusChip(label: latest.severity, alert: true),
              const SizedBox(height: 8),
              Text('${latest.category} · ${latest.state}'),
              const SizedBox(height: 4),
              Text(latest.explanation),
              const SizedBox(height: 6),
              Text(
                'Created ${_formatDateTime(latest.createdAt)} · ${latest.source}',
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _alertsPanel(FarmDashboard snapshot, bool compact) {
    final children = <Widget>[];
    if (snapshot.activeAlerts.isEmpty) {
      children.add(
        const Padding(
          padding: EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: _muted),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No active persisted alerts were returned for this farm.',
                  style: TextStyle(color: _muted),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      children.addAll(snapshot.activeAlerts.map((alert) {
        final animal = snapshot.animals
            .where((item) => item.id == alert.animalId)
            .firstOrNull;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFFFF1E9),
            child: Icon(
              Icons.warning_amber,
              color: _severityColor(alert.severity),
            ),
          ),
          title: Text(
            '${alert.category} · ${animal?.tagIdentifier ?? 'Animal ${alert.animalId ?? '—'}'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${alert.severity} · ${alert.state} · ${_formatDateTime(alert.createdAt)}\n'
            '${alert.explanation}',
            maxLines: compact ? 4 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
          trailing: IconButton(
            tooltip: 'Inspect persisted alert',
            onPressed: () => _inspectAlert(snapshot.farm.id, alert),
            icon: const Icon(Icons.open_in_new),
          ),
        );
      }));
    }

    if (snapshot.activeAlertsTruncated) {
      children.add(
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: _InlineNotice(
            message:
                'More active alerts exist than are shown in this dashboard snapshot.',
            isError: false,
          ),
        ),
      );
    }
    if (snapshot.recentAlertHistory.isNotEmpty) {
      children.add(const Divider(height: 1));
      children.add(
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 14, 18, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Recent alert history',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
      children.addAll(snapshot.recentAlertHistory.map((alert) {
        final animal = snapshot.animals
            .where((item) => item.id == alert.animalId)
            .firstOrNull;
        return ListTile(
          dense: true,
          leading: const Icon(Icons.history, color: _muted),
          title: Text(
            '${alert.category} · ${animal?.tagIdentifier ?? 'Animal ${alert.animalId ?? '—'}'}',
          ),
          subtitle: Text(
            '${alert.state} · ${_formatDateTime(alert.createdAt)} · ${alert.source}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: IconButton(
            tooltip: 'Inspect alert history',
            onPressed: () => _inspectAlert(snapshot.farm.id, alert),
            icon: const Icon(Icons.open_in_new),
          ),
        );
      }));
    }
    if (snapshot.alertHistoryTruncated) {
      children.add(
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: _InlineNotice(
            message:
                'More alert history is available than is shown in this dashboard snapshot.',
            isError: false,
          ),
        ),
      );
    }
    return Card(
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _deviceDetails(Telemetry? telemetry, CollarReading? collar) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Collar and sensor details',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _DetailItem(
                  icon: Icons.signal_cellular_alt,
                  title: 'Communication',
                  value: _communicationLabel(
                    telemetry?.loraCommunicationStatus,
                  ),
                ),
                _DetailItem(
                  icon: Icons.battery_std,
                  title: 'Battery',
                  value: telemetry?.batteryPercent == null
                      ? 'Unavailable'
                      : '${telemetry!.batteryPercent!.toStringAsFixed(0)}% · ${telemetry.batteryCondition ?? 'Condition unknown'}',
                ),
                _DetailItem(
                  icon: Icons.memory,
                  title: 'Controller',
                  value: telemetry?.esp32Status ?? 'Unavailable',
                ),
                _DetailItem(
                  icon: Icons.network_check,
                  title: 'Signal strength',
                  value: telemetry?.loraRssiDbm == null
                      ? 'Unavailable'
                      : '${telemetry!.loraRssiDbm} dBm',
                ),
                _DetailItem(
                  icon: Icons.sensors,
                  title: 'Data origin',
                  value: _originLabel(telemetry?.dataOrigin),
                ),
                _DetailItem(
                  icon: Icons.watch_later_outlined,
                  title: 'Collar last seen',
                  value: _formatDateTime(collar?.lastSeenAt),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle({
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _alertsSummary(FarmDashboard snapshot) => Text(
        '${snapshot.activeAlerts.length} active',
        style: TextStyle(
          color:
              snapshot.activeAlerts.isEmpty ? _forest : const Color(0xFFB34F4F),
          fontWeight: FontWeight.w600,
        ),
      );

  Future<void> _inspectAlert(int farmId, DashboardAlert alert) async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _AlertInspector(api: widget.api, farmId: farmId, alert: alert),
    );
  }
}

class _AlertInspector extends StatefulWidget {
  const _AlertInspector({
    required this.api,
    required this.farmId,
    required this.alert,
  });

  final DashboardSource api;
  final int farmId;
  final DashboardAlert alert;

  @override
  State<_AlertInspector> createState() => _AlertInspectorState();
}

class _AlertInspectorState extends State<_AlertInspector> {
  AlertDetail? _detail;
  List<SmartResponseNotification> _notifications = const [];
  String? _error;
  String? _notificationError;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _detail = await widget.api.getAlertDetail(
        widget.farmId,
        widget.alert.alertId,
      );
    } on ApiException catch (error) {
      _error = error.message;
    } on Exception {
      _error = 'Alert details are unavailable.';
    }

    try {
      _notifications = await widget.api.getAlertNotifications(
        widget.farmId,
        widget.alert.alertId,
      );
    } on ApiException catch (error) {
      _notificationError = error.message;
    } on Exception {
      _notificationError = 'Notification delivery records are unavailable.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final evidence = _detail?.evidence;
    return AlertDialog(
      title: Text('Alert #${widget.alert.alertId}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 520),
        child: SingleChildScrollView(
          child: _loading
              ? const SizedBox(
                  height: 140,
                  child: Center(child: CircularProgressIndicator()),
                )
              : _error != null
                  ? Text(_error!)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('State: ${_detail?.state ?? widget.alert.state}'),
                        Text(
                          'Created: ${_formatDateTime(_detail?.createdAt ?? widget.alert.createdAt)}',
                        ),
                        Text(
                          'Supporting detections: ${_detail?.supportingDetectionCount ?? 0}',
                        ),
                        if (evidence != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Evidence: ${optionalString(evidence['category']) ?? widget.alert.category}',
                          ),
                          Text(
                            'Severity: ${optionalString(evidence['severity']) ?? widget.alert.severity}',
                          ),
                          Text(
                            optionalString(evidence['explanation']) ??
                                widget.alert.explanation,
                          ),
                        ],
                        const SizedBox(height: 18),
                        const Text(
                          'SmartResponse delivery',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (_notificationError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(_notificationError!),
                          )
                        else if (_notifications.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'No notification record is available for this alert.',
                            ),
                          )
                        else
                          ..._notifications.map((item) {
                            final confirmed = item.confirmedDeliveredAt;
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                '${item.channel}: ${confirmed == null ? 'Delivery not confirmed (${item.status})' : 'Delivered ${_formatDateTime(confirmed)}'}'
                                ' · ${item.attemptCount} attempt(s)',
                              ),
                            );
                          }),
                      ],
                    ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  Icon(icon, color: color),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({
    required this.icon,
    required this.title,
    required this.value,
    this.tint = _forest,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 140, maxWidth: 210),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: tint),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimalCell extends StatelessWidget {
  const _AnimalCell({required this.animal});

  final Animal animal;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            animal.tagIdentifier,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (animal.name?.isNotEmpty ?? false)
            Text(
              animal.name!,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.alert});

  final String label;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final color = alert ? const Color(0xFFB34F4F) : _forest;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFF9D4747) : _forest;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: TextStyle(color: color)),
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
          Icon(icon, size: 38, color: _muted),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

CollarReading? _collarFor(FarmDashboard snapshot, int animalId) {
  final matches = snapshot.collars
      .where((collar) => collar.animalId == animalId)
      .toList()
    ..sort((a, b) {
      if (a.active != b.active) return a.active ? -1 : 1;
      return (b.lastSeenAt ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
        a.lastSeenAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
    });
  return matches.isEmpty ? null : matches.first;
}

String _temperatureLabel(double? value) =>
    value == null ? 'Unavailable' : '${value.toStringAsFixed(1)} °C';

String _freshnessLabel(Telemetry? telemetry, int staleAfterSeconds) {
  if (telemetry == null) return 'No telemetry';
  final lastReceived = telemetry.receivedAt ?? telemetry.measuredAt;
  if (lastReceived == null) return 'Freshness unknown';
  if (DateTime.now().toUtc().difference(lastReceived).inSeconds >
      staleAfterSeconds) {
    return 'Stale telemetry';
  }
  return 'Latest persisted reading';
}

String _monitoringStatus(
  Telemetry? telemetry,
  int staleAfterSeconds,
  DashboardAlert? alert,
) {
  if (alert != null) return 'Attention';
  if (telemetry == null) return 'Unknown · no telemetry';
  final freshness = _freshnessLabel(telemetry, staleAfterSeconds);
  if (freshness == 'Stale telemetry') return 'Unknown · stale';
  if (freshness == 'Freshness unknown') return 'Unknown';
  return 'Monitoring';
}

String _riskLabel(
  MlAssessment? assessment,
  DashboardAlert? alert,
  Telemetry? telemetry,
  FarmDashboard snapshot,
) {
  if (alert != null) return alert.severity;
  if (telemetry == null ||
      _freshnessLabel(telemetry, snapshot.telemetryStaleAfterSeconds) !=
          'Latest persisted reading') {
    return 'Unknown';
  }
  if (assessment?.status.toUpperCase() != 'COMPLETED') return 'Unknown';
  return assessment?.riskCategory ?? 'Unknown';
}

String _analysisSummary(MlAssessment? assessment) {
  if (assessment?.status.toUpperCase() != 'COMPLETED') {
    return 'ML assessment unavailable';
  }
  return assessment?.explanation?.trim().isNotEmpty == true
      ? assessment!.explanation!
      : assessment!.riskCategory ?? 'Assessment completed';
}

String _assessmentLabel(MlAssessment? assessment) {
  if (assessment?.status.toUpperCase() != 'COMPLETED') {
    return 'ML assessment unavailable';
  }
  return assessment?.riskCategory ?? 'Completed';
}

String _gpsLabel(Telemetry? telemetry) {
  final lat = telemetry?.gpsLatitude;
  final lon = telemetry?.gpsLongitude;
  final status = telemetry?.gpsFixStatus?.toUpperCase();
  const validStatuses = {
    'FIX',
    'FIXED',
    'VALID',
    'GPS_FIX',
    '3D_FIX',
    'FIX_2D',
    'FIX_3D',
  };
  if (lat == null || lon == null || !validStatuses.contains(status)) {
    return 'Unavailable${status == null ? '' : ' · $status'}';
  }
  return '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}';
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

String _originLabel(String? value) {
  if (value == null || value.isEmpty) return 'Unknown';
  return switch (value.toUpperCase()) {
    'PHYSICAL' => 'Physical telemetry',
    'SIMULATED' => 'Simulated telemetry',
    _ => 'Unknown · $value',
  };
}

String _formatDateTime(DateTime? value) {
  if (value == null) return 'Unavailable';
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$month/$day/${local.year} $hour:$minute';
}

Color _severityColor(String severity) {
  return switch (severity.toUpperCase()) {
    'CRITICAL' || 'HIGH' => const Color(0xFFB33A3A),
    'MEDIUM' => const Color(0xFFB77728),
    _ => const Color(0xFF557B9B),
  };
}
