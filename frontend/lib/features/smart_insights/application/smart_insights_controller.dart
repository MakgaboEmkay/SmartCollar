import 'package:flutter/foundation.dart';

import '../../farms/data/farm_api_client.dart';
import '../../farms/data/farm_models.dart';
import '../data/smart_insights_api_client.dart';
import '../data/smart_insights_models.dart';

enum SmartInsightsFailureKind {
  unauthorized,
  forbidden,
  network,
  server,
  request,
}

class SmartInsightsFailure {
  const SmartInsightsFailure({required this.kind, required this.message});

  final SmartInsightsFailureKind kind;
  final String message;

  factory SmartInsightsFailure.fromApiError(String message, int? statusCode) {
    final kind = switch (statusCode) {
      401 => SmartInsightsFailureKind.unauthorized,
      403 => SmartInsightsFailureKind.forbidden,
      null => SmartInsightsFailureKind.network,
      >= 500 => SmartInsightsFailureKind.server,
      _ => SmartInsightsFailureKind.request,
    };
    return SmartInsightsFailure(kind: kind, message: message);
  }
}

class SmartInsightsController extends ChangeNotifier {
  SmartInsightsController({
    required FarmApiClient farmClient,
    required SmartInsightsApiClient insightsClient,
    DateTime Function()? clock,
    int? Function()? farmPreference,
  }) : _farmApiClient = farmClient,
       _insightsApiClient = insightsClient,
       _clock = clock ?? DateTime.now,
       _preferredFarmId = farmPreference {
    final today = _dateOnly(_clock());
    to = today;
    from = today.subtract(const Duration(days: 29));
  }

  final FarmApiClient _farmApiClient;
  final SmartInsightsApiClient _insightsApiClient;
  final DateTime Function() _clock;
  final int? Function()? _preferredFarmId;
  final List<FarmResponse> _farms = [];
  int _farmRequestId = 0;
  int _insightsRequestId = 0;
  bool _disposed = false;

  List<FarmResponse> get farms => List.unmodifiable(_farms);

  FarmResponse? selectedFarm;
  SmartInsightsResponse? response;
  late DateTime from;
  late DateTime to;
  String dataOrigin = 'ALL';
  bool isLoadingFarms = false;
  bool isLoading = false;
  bool isExporting = false;
  SmartInsightsFailure? farmsFailure;
  SmartInsightsFailure? failure;

  Future<void> loadFarms() async {
    if (isLoadingFarms) {
      return;
    }
    final requestId = ++_farmRequestId;
    isLoadingFarms = true;
    farmsFailure = null;
    _notify();
    try {
      final result = <FarmResponse>[];
      var page = 0;
      while (true) {
        final response = await _farmApiClient.listFarms(page: page, size: 100);
        result.addAll(response.content);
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
        ..addAll(result);
      final selectedId = selectedFarm?.id ?? _preferredFarmId?.call();
      final nextFarm =
          _farms.where((farm) => farm.id == selectedId).firstOrNull ??
          (_farms.isEmpty ? null : _farms.first);
      if (nextFarm == null) {
        selectedFarm = null;
        response = null;
        _notify();
      } else {
        await selectFarm(nextFarm.id);
      }
    } on FarmApiException catch (exception) {
      if (requestId == _farmRequestId) {
        farmsFailure = SmartInsightsFailure.fromApiError(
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
    if (farm == null || selectedFarm?.id == farmId && isLoading) {
      return;
    }
    selectedFarm = farm;
    response = null;
    failure = null;
    _notify();
    await _loadOverview();
  }

  Future<void> setPeriod(DateTime nextFrom, DateTime nextTo) async {
    final normalizedFrom = _dateOnly(nextFrom);
    final normalizedTo = _dateOnly(nextTo);
    if (normalizedFrom.isAfter(normalizedTo)) {
      throw ArgumentError.value(nextFrom, 'from', 'Must not be after to.');
    }
    if (normalizedTo.difference(normalizedFrom).inDays >= 366) {
      throw ArgumentError.value(
        nextTo,
        'to',
        'Period must be at most 366 days.',
      );
    }
    if (from == normalizedFrom && to == normalizedTo) {
      return;
    }
    from = normalizedFrom;
    to = normalizedTo;
    await _loadOverview();
  }

  Future<void> setDataOrigin(String value) async {
    if (!const {'ALL', 'PHYSICAL', 'SIMULATED'}.contains(value)) {
      throw ArgumentError.value(value, 'dataOrigin', 'Unsupported origin.');
    }
    if (dataOrigin == value) {
      return;
    }
    dataOrigin = value;
    await _loadOverview();
  }

  Future<void> refresh() => _loadOverview();

  Future<String?> exportCsv() async {
    final farmId = selectedFarm?.id;
    if (farmId == null || isExporting) {
      return null;
    }
    isExporting = true;
    failure = null;
    _notify();
    try {
      return await _insightsApiClient.exportCsv(
        farmId: farmId,
        from: from,
        to: to,
        dataOrigin: dataOrigin,
      );
    } on SmartInsightsApiException catch (exception) {
      failure = SmartInsightsFailure.fromApiError(
        exception.message,
        exception.statusCode,
      );
      return null;
    } finally {
      isExporting = false;
      _notify();
    }
  }

  Future<void> _loadOverview() async {
    final farmId = selectedFarm?.id;
    if (farmId == null || _disposed) {
      return;
    }
    final requestId = ++_insightsRequestId;
    isLoading = true;
    failure = null;
    _notify();
    try {
      final result = await _insightsApiClient.getOverview(
        farmId: farmId,
        from: from,
        to: to,
        dataOrigin: dataOrigin,
      );
      if (_isCurrentRequest(requestId, farmId)) {
        response = result;
      }
    } on SmartInsightsApiException catch (exception) {
      if (_isCurrentRequest(requestId, farmId)) {
        failure = SmartInsightsFailure.fromApiError(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (_isCurrentRequest(requestId, farmId)) {
        isLoading = false;
        _notify();
      }
    }
  }

  bool _isCurrentRequest(int requestId, int farmId) =>
      !_disposed &&
      requestId == _insightsRequestId &&
      selectedFarm?.id == farmId;

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _insightsRequestId++;
    _farmRequestId++;
    super.dispose();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
