import 'package:flutter/foundation.dart';

import '../data/farm_api_client.dart';
import '../data/farm_models.dart';

class FarmController extends ChangeNotifier {
  FarmController(this._farmApiClient);

  final FarmApiClient _farmApiClient;
  final List<FarmResponse> _farms = [];

  FarmResponse? selectedFarm;
  String? errorMessage;
  String? detailsErrorMessage;
  String? successMessage;
  bool isLoading = false;
  bool isRefreshing = false;
  bool isLoadingMore = false;
  bool isLoadingDetails = false;
  bool isRegistering = false;
  int _page = -1;
  int _totalPages = 0;
  int totalElements = 0;
  bool _disposed = false;

  List<FarmResponse> get farms => List.unmodifiable(_farms);
  bool get hasMore => _page >= 0 && _page + 1 < _totalPages;

  Future<void> loadFarms({bool refresh = false}) async {
    if (isLoading || isRefreshing || isLoadingMore) {
      return;
    }
    if (!refresh && _page >= 0) {
      return;
    }

    isLoading = !refresh;
    isRefreshing = refresh;
    errorMessage = null;
    _notify();

    try {
      final response = await _farmApiClient.listFarms();
      _farms
        ..clear()
        ..addAll(response.content);
      _page = response.page;
      _totalPages = response.totalPages;
      totalElements = response.totalElements;
    } on FarmApiException catch (exception) {
      errorMessage = exception.message;
    } finally {
      isLoading = false;
      isRefreshing = false;
      _notify();
    }
  }

  Future<void> refreshFarms({FarmResponse? createdFarm}) async {
    await loadFarms(refresh: true);
    if (createdFarm != null) {
      _farms.removeWhere((farm) => farm.id == createdFarm.id);
      _farms.insert(0, createdFarm);
      if (totalElements < _farms.length) {
        totalElements = _farms.length;
      }
      successMessage = '${createdFarm.name} was registered successfully.';
      _notify();
    }
  }

  Future<void> loadMore() async {
    if (!hasMore || isLoading || isRefreshing || isLoadingMore) {
      return;
    }
    isLoadingMore = true;
    errorMessage = null;
    _notify();

    try {
      final response = await _farmApiClient.listFarms(page: _page + 1);
      for (final farm in response.content) {
        if (!_farms.any((existing) => existing.id == farm.id)) {
          _farms.add(farm);
        }
      }
      _page = response.page;
      _totalPages = response.totalPages;
      totalElements = response.totalElements;
    } on FarmApiException catch (exception) {
      errorMessage = exception.message;
    } finally {
      isLoadingMore = false;
      _notify();
    }
  }

  Future<FarmResponse?> loadFarm(int farmId) async {
    if (isLoadingDetails) {
      return null;
    }
    selectedFarm = null;
    detailsErrorMessage = null;
    isLoadingDetails = true;
    _notify();

    try {
      selectedFarm = await _farmApiClient.getFarm(farmId);
      return selectedFarm;
    } on FarmApiException catch (exception) {
      detailsErrorMessage = exception.message;
      return null;
    } finally {
      isLoadingDetails = false;
      _notify();
    }
  }

  Future<FarmResponse?> registerFarm(FarmRequest request) async {
    if (isRegistering) {
      return null;
    }
    isRegistering = true;
    errorMessage = null;
    _notify();

    try {
      return await _farmApiClient.createFarm(request);
    } on FarmApiException catch (exception) {
      errorMessage = exception.message;
      return null;
    } finally {
      isRegistering = false;
      _notify();
    }
  }

  void clearMessages() {
    errorMessage = null;
    detailsErrorMessage = null;
    successMessage = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
