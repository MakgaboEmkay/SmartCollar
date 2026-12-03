import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../farms/data/farm_api_client.dart';
import '../../farms/data/farm_models.dart';
import '../data/monitoring_api_client.dart';
import '../data/monitoring_models.dart';

enum MonitoringFailureKind { unauthorized, forbidden, network, server, request }

class MonitoringFailure {
  const MonitoringFailure({required this.kind, required this.message});

  final MonitoringFailureKind kind;
  final String message;

  factory MonitoringFailure.fromApiError(String message, int? statusCode) {
    final kind = switch (statusCode) {
      401 => MonitoringFailureKind.unauthorized,
      403 => MonitoringFailureKind.forbidden,
      null => MonitoringFailureKind.network,
      >= 500 => MonitoringFailureKind.server,
      _ => MonitoringFailureKind.request,
    };
    return MonitoringFailure(kind: kind, message: message);
  }
}

class MonitoringController extends ChangeNotifier {
  MonitoringController(
    this._farmApiClient,
    this._monitoringApiClient, {
    Duration staleAfter = AppConfig.telemetryStaleAfter,
    Duration simulatorGatewayStatusStaleAfter =
        AppConfig.simulatorGatewayStatusStaleAfter,
    Duration pollingInterval = AppConfig.monitoringRefreshInterval,
    DateTime Function()? clock,
  }) : staleAfter = staleAfter,
       simulatorGatewayStatusStaleAfter = simulatorGatewayStatusStaleAfter,
       pollingInterval = pollingInterval,
       _clock = clock ?? DateTime.now {
    if (staleAfter <= Duration.zero) {
      throw ArgumentError.value(staleAfter, 'staleAfter', 'Must be positive.');
    }
    if (pollingInterval <= Duration.zero) {
      throw ArgumentError.value(
        pollingInterval,
        'pollingInterval',
        'Must be positive.',
      );
    }
    if (simulatorGatewayStatusStaleAfter <= Duration.zero) {
      throw ArgumentError.value(
        simulatorGatewayStatusStaleAfter,
        'simulatorGatewayStatusStaleAfter',
        'Must be positive.',
      );
    }
    historyTo = _clock();
    historyFrom = historyTo.subtract(const Duration(hours: 24));
  }

  final FarmApiClient _farmApiClient;
  final MonitoringApiClient _monitoringApiClient;
  final DateTime Function() _clock;
  final Duration staleAfter;
  final Duration simulatorGatewayStatusStaleAfter;
  final Duration pollingInterval;
  final List<FarmResponse> _farms = [];
  final List<CollarResponse> _collars = [];
  final List<AnimalResponse> _animals = [];
  Timer? _staleTimer;
  Timer? _pollTimer;
  Future<void>? _latestWorker;
  bool _latestRequestQueued = false;
  int _historyRequestId = 0;
  int _requestedHistoryPage = 0;
  int _farmRequestId = 0;
  int _inventoryRequestId = 0;
  int _latestRequestId = 0;
  bool _disposed = false;
  final Set<String> _retryingRejectedEventUuids = <String>{};

  List<FarmResponse> get farms => List.unmodifiable(_farms);
  List<CollarResponse> get collars => List.unmodifiable(_collars);
  List<AnimalResponse> get animals => List.unmodifiable(_animals);

  FarmResponse? selectedFarm;
  CollarResponse? selectedCollar;
  TelemetryReadingResponse? latestReading;
  SimulatorGatewayHealthResponse? simulatorGatewayHealth;
  TelemetryHistoryResponse? historyResponse;
  DateTime historyFrom = DateTime.utc(2000);
  DateTime historyTo = DateTime.utc(2000);
  MonitoringFailure? farmsFailure;
  MonitoringFailure? inventoryFailure;
  MonitoringFailure? latestFailure;
  MonitoringFailure? simulatorGatewayFailure;
  MonitoringFailure? historyFailure;
  bool isLoadingFarms = false;
  bool isLoadingInventory = false;
  bool isLoadingLatest = false;
  bool isLoadingHistory = false;
  bool hasLoadedLatest = false;
  bool isLoadingSimulatorGatewayHealth = false;
  bool hasLoadedSimulatorGatewayHealth = false;
  bool hasLoadedHistory = false;
  int historyPage = 0;

  bool get isLatestTelemetryStale {
    final reading = latestReading;
    return reading != null &&
        !_clock().isBefore(reading.measuredAt.add(staleAfter));
  }

  bool get isSimulatorGatewayStatusStale {
    final health = simulatorGatewayHealth;
    final lastReportedAt = health?.lastReportedAt;
    return health != null &&
        (lastReportedAt == null ||
            !_clock().isBefore(
              lastReportedAt.add(simulatorGatewayStatusStaleAfter),
            ));
  }

  bool get isPolling => _pollTimer != null;

  bool isRetryingRejectedReading(String eventUuid) =>
      _retryingRejectedEventUuids.contains(eventUuid);

  Future<SimulatorRetryCommandResponse> retryRejectedReading({
    required String gatewayId,
    required int collarId,
    required String eventUuid,
  }) async {
    final farmId = selectedFarm?.id;
    final health = simulatorGatewayHealth;
    if (farmId == null ||
        health == null ||
        !health.canRetryRejectedReadings ||
        !health.rejectedReadings.any(
          (reading) =>
              reading.collarId == collarId &&
              reading.eventUuid == eventUuid &&
              reading.status == 'REJECTED',
        )) {
      throw const MonitoringApiException(
        'This reading is not available for retry with your current access.',
        statusCode: 403,
      );
    }

    _retryingRejectedEventUuids.add(eventUuid);
    _notify();
    try {
      final command = await _monitoringApiClient.requestRejectedReadingRetry(
        farmId: farmId,
        gatewayId: gatewayId,
        collarId: collarId,
        eventUuid: eventUuid,
      );
      await refreshLatest();
      return command;
    } finally {
      _retryingRejectedEventUuids.remove(eventUuid);
      _notify();
    }
  }

  AnimalResponse? currentAnimalFor(CollarResponse collar) {
    final animalId = collar.animalId;
    if (animalId == null) {
      return null;
    }
    for (final animal in _animals) {
      if (animal.id == animalId) {
        return animal;
      }
    }
    return null;
  }

  AnimalResponse? animalForReading(TelemetryReadingResponse reading) {
    final animalId = reading.animalAssignment?.animalId;
    if (animalId == null) {
      return null;
    }
    for (final animal in _animals) {
      if (animal.id == animalId) {
        return animal;
      }
    }
    return null;
  }

  Future<void> loadFarms() async {
    if (isLoadingFarms) {
      return;
    }

    final requestId = ++_farmRequestId;
    isLoadingFarms = true;
    farmsFailure = null;
    _notify();
    try {
      final farms = <FarmResponse>[];
      var page = 0;
      while (true) {
        final response = await _farmApiClient.listFarms(page: page, size: 100);
        farms.addAll(response.content);
        if (response.last || response.content.isEmpty) {
          break;
        }
        page++;
      }

      if (requestId != _farmRequestId) {
        return;
      }
      _farms
        ..clear()
        ..addAll(farms);
      _notify();
      if (_farms.isNotEmpty) {
        await selectFarm(_farms.first.id);
      }
    } on FarmApiException catch (exception) {
      if (requestId == _farmRequestId) {
        farmsFailure = MonitoringFailure.fromApiError(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _farmRequestId) {
        isLoadingFarms = false;
        _notify();
      }
    }
  }

  Future<void> selectFarm(int farmId) async {
    FarmResponse? farm;
    for (final item in _farms) {
      if (item.id == farmId) {
        farm = item;
        break;
      }
    }
    if (farm == null || selectedFarm?.id == farmId && isLoadingInventory) {
      return;
    }

    final requestId = ++_inventoryRequestId;
    _latestRequestId++;
    _latestRequestQueued = false;
    _historyRequestId++;
    _staleTimer?.cancel();
    selectedFarm = farm;
    selectedCollar = null;
    latestReading = null;
    simulatorGatewayHealth = null;
    latestFailure = null;
    simulatorGatewayFailure = null;
    hasLoadedLatest = false;
    hasLoadedSimulatorGatewayHealth = false;
    isLoadingSimulatorGatewayHealth = selectedCollar?.collarType == 'SIMULATED';
    historyResponse = null;
    historyFailure = null;
    hasLoadedHistory = false;
    isLoadingHistory = false;
    _resetHistoryRange();
    _collars.clear();
    _animals.clear();
    inventoryFailure = null;
    isLoadingInventory = true;
    isLoadingLatest = false;
    _notify();

    try {
      final (collars, animals) = await _loadFarmInventory(farmId);
      if (requestId != _inventoryRequestId) {
        return;
      }
      _collars.addAll(collars);
      _animals.addAll(animals);
      isLoadingInventory = false;
      _notify();
      if (_collars.isNotEmpty) {
        await selectCollar(_collars.first.id);
      }
    } on MonitoringApiException catch (exception) {
      if (requestId == _inventoryRequestId) {
        inventoryFailure = MonitoringFailure.fromApiError(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _inventoryRequestId && isLoadingInventory) {
        isLoadingInventory = false;
        _notify();
      }
    }
  }

  Future<void> selectCollar(int collarId) async {
    if (selectedFarm == null ||
        !_collars.any((collar) => collar.id == collarId)) {
      return;
    }

    _latestRequestId++;
    _historyRequestId++;
    _staleTimer?.cancel();
    selectedCollar = _collars.firstWhere((collar) => collar.id == collarId);
    latestReading = null;
    simulatorGatewayHealth = null;
    latestFailure = null;
    simulatorGatewayFailure = null;
    hasLoadedLatest = false;
    hasLoadedSimulatorGatewayHealth = false;
    isLoadingSimulatorGatewayHealth = false;
    historyResponse = null;
    historyFailure = null;
    hasLoadedHistory = false;
    isLoadingHistory = false;
    historyPage = 0;
    _resetHistoryRange();
    _notify();

    await _queueLatestRequest();
  }

  Future<void> retryInventory() async {
    final farmId = selectedFarm?.id;
    if (farmId != null) {
      await selectFarm(farmId);
    }
  }

  Future<void> retryLatest() async {
    await refreshLatest();
  }

  Future<void> refreshLatest({bool fromPolling = false}) {
    if (selectedFarm == null || selectedCollar == null) {
      return Future<void>.value();
    }
    if (fromPolling && _latestWorker != null) {
      return Future<void>.value();
    }
    return _queueLatestRequest();
  }

  void startPolling() {
    if (_pollTimer != null) {
      return;
    }
    _pollTimer = Timer.periodic(pollingInterval, (_) {
      unawaited(refreshLatest(fromPolling: true));
    });
    unawaited(refreshLatest(fromPolling: true));
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _staleTimer?.cancel();
    _staleTimer = null;
  }

  void setHistoryRange({required DateTime from, required DateTime to}) {
    _historyRequestId++;
    historyFrom = from;
    historyTo = to;
    historyPage = 0;
    _requestedHistoryPage = 0;
    historyResponse = null;
    historyFailure = null;
    hasLoadedHistory = false;
    isLoadingHistory = false;
    _notify();
  }

  Future<void> loadHistory({DateTime? from, DateTime? to, int page = 0}) async {
    final farmId = selectedFarm?.id;
    final collarId = selectedCollar?.id;
    if (farmId == null || collarId == null) {
      return;
    }

    final requestId = ++_historyRequestId;
    final requestedFrom = from ?? historyFrom;
    final requestedTo = to ?? historyTo;
    historyFrom = requestedFrom;
    historyTo = requestedTo;
    historyPage = page;
    _requestedHistoryPage = page;
    historyResponse = null;
    historyFailure = null;
    hasLoadedHistory = false;
    isLoadingHistory = true;
    _notify();

    try {
      final response = await _monitoringApiClient.getTelemetryHistory(
        farmId: farmId,
        collarId: collarId,
        from: requestedFrom,
        to: requestedTo,
        page: page,
      );
      if (_isCurrentHistoryRequest(requestId, farmId, collarId)) {
        historyResponse = response;
        historyPage = response.page;
        hasLoadedHistory = true;
      }
    } on MonitoringApiException catch (exception) {
      if (_isCurrentHistoryRequest(requestId, farmId, collarId)) {
        historyFailure = MonitoringFailure.fromApiError(
          exception.message,
          exception.statusCode,
        );
        hasLoadedHistory = true;
      }
    } finally {
      if (_isCurrentHistoryRequest(requestId, farmId, collarId)) {
        isLoadingHistory = false;
        _notify();
      }
    }
  }

  Future<void> retryHistory() => loadHistory(
    from: historyFrom,
    to: historyTo,
    page: _requestedHistoryPage,
  );

  Future<void> loadHistoryPage(int page) {
    final response = historyResponse;
    if (response == null ||
        page < 0 ||
        page >= response.totalPages ||
        isLoadingHistory) {
      return Future<void>.value();
    }
    return loadHistory(from: historyFrom, to: historyTo, page: page);
  }

  Future<void> refresh() async {
    if (selectedCollar != null) {
      await refreshLatest();
    } else if (selectedFarm == null) {
      await loadFarms();
    } else {
      await retryInventory();
    }
  }

  Future<(List<CollarResponse>, List<AnimalResponse>)> _loadFarmInventory(
    int farmId,
  ) async {
    late List<CollarResponse> collars;
    late List<AnimalResponse> animals;
    await Future.wait<void>([
      _loadAllPages<CollarResponse>(
        (page) => _monitoringApiClient.listCollars(
          farmId: farmId,
          page: page,
          size: 100,
        ),
      ).then<void>((value) {
        collars = value;
      }),
      _loadAllPages<AnimalResponse>(
        (page) => _monitoringApiClient.listAnimals(
          farmId: farmId,
          page: page,
          size: 100,
        ),
      ).then<void>((value) {
        animals = value;
      }),
    ]);
    return (collars, animals);
  }

  Future<List<T>> _loadAllPages<T>(
    Future<MonitoringPageResponse<T>> Function(int page) loadPage,
  ) async {
    final content = <T>[];
    var page = 0;
    while (true) {
      final response = await loadPage(page);
      content.addAll(response.content);
      if (response.last || response.content.isEmpty) {
        return content;
      }
      page++;
    }
  }

  Future<void> _queueLatestRequest() {
    if (selectedFarm == null || selectedCollar == null) {
      return Future<void>.value();
    }

    _latestRequestQueued = true;
    final runningWorker = _latestWorker;
    if (runningWorker != null) {
      return runningWorker;
    }

    isLoadingLatest = true;
    _notify();
    final worker = _runLatestRequestQueue();
    _latestWorker = worker;
    return worker;
  }

  Future<void> _runLatestRequestQueue() async {
    try {
      while (_latestRequestQueued) {
        _latestRequestQueued = false;
        final farmId = selectedFarm?.id;
        final collarId = selectedCollar?.id;
        if (farmId == null || collarId == null) {
          break;
        }
        final requestId = _latestRequestId;

        try {
          final reading = await _monitoringApiClient.getLatestTelemetry(
            farmId: farmId,
            collarId: collarId,
          );
          if (_isCurrentLatestRequest(requestId, farmId, collarId)) {
            latestReading = reading;
            latestFailure = null;
            hasLoadedLatest = true;
            _scheduleStaleNotification();
          }
        } on MonitoringApiException catch (exception) {
          if (_isCurrentLatestRequest(requestId, farmId, collarId)) {
            latestFailure = MonitoringFailure.fromApiError(
              exception.message,
              exception.statusCode,
            );
            hasLoadedLatest = true;
          }
        }
        if (_isCurrentLatestRequest(requestId, farmId, collarId) &&
            selectedCollar?.collarType == 'SIMULATED') {
          isLoadingSimulatorGatewayHealth = true;
          try {
            final health = await _monitoringApiClient.getSimulatorGatewayHealth(
              farmId: farmId,
              collarId: collarId,
            );
            if (_isCurrentLatestRequest(requestId, farmId, collarId)) {
              simulatorGatewayHealth = health;
              simulatorGatewayFailure = null;
              hasLoadedSimulatorGatewayHealth = true;
              _scheduleStaleNotification();
            }
          } on MonitoringApiException catch (exception) {
            if (_isCurrentLatestRequest(requestId, farmId, collarId)) {
              simulatorGatewayFailure = MonitoringFailure.fromApiError(
                exception.message,
                exception.statusCode,
              );
              hasLoadedSimulatorGatewayHealth = true;
            }
          } finally {
            if (_isCurrentLatestRequest(requestId, farmId, collarId)) {
              isLoadingSimulatorGatewayHealth = false;
            }
          }
        }
        _notify();
      }
    } finally {
      _latestWorker = null;
      isLoadingLatest = false;
      _notify();
    }
  }

  bool _isCurrentLatestRequest(int requestId, int farmId, int collarId) =>
      !_disposed &&
      requestId == _latestRequestId &&
      selectedFarm?.id == farmId &&
      selectedCollar?.id == collarId;

  bool _isCurrentHistoryRequest(int requestId, int farmId, int collarId) =>
      !_disposed &&
      requestId == _historyRequestId &&
      selectedFarm?.id == farmId &&
      selectedCollar?.id == collarId;

  void _resetHistoryRange() {
    historyTo = _clock();
    historyFrom = historyTo.subtract(const Duration(hours: 24));
    historyPage = 0;
    _requestedHistoryPage = 0;
  }

  void _scheduleStaleNotification() {
    _staleTimer?.cancel();
    if (_disposed) {
      return;
    }
    final now = _clock();
    final reading = latestReading;
    final health = simulatorGatewayHealth;
    final gatewayStatusDeadline = health?.lastReportedAt?.add(
      simulatorGatewayStatusStaleAfter,
    );
    final deadlines = <DateTime>[
      if (reading != null && reading.measuredAt.add(staleAfter).isAfter(now))
        reading.measuredAt.add(staleAfter),
      if (gatewayStatusDeadline != null && gatewayStatusDeadline.isAfter(now))
        gatewayStatusDeadline,
    ];
    if (deadlines.isEmpty) {
      return;
    }

    deadlines.sort();
    final remaining = deadlines.first.difference(now);
    _staleTimer = Timer(remaining, () {
      _notify();
      _scheduleStaleNotification();
    });
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    stopPolling();
    _staleTimer?.cancel();
    super.dispose();
  }
}
