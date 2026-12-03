import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../farms/data/farm_api_client.dart';
import '../../farms/data/farm_models.dart';
import '../../herd_guardian/data/herd_guardian_api_client.dart';
import '../../monitoring/data/monitoring_api_client.dart';
import '../../monitoring/data/monitoring_models.dart';
import '../data/smartcare_api_client.dart';
import '../data/smartcare_models.dart';

class SmartCareAnimalOverview {
  const SmartCareAnimalOverview({
    required this.animal,
    required this.profile,
    required this.vaccinations,
    required this.treatments,
    required this.reminders,
    required this.recentRecords,
  });

  final AnimalResponse animal;
  final SmartCareHealthProfile? profile;
  final List<SmartCareVaccination> vaccinations;
  final List<SmartCareTreatment> treatments;
  final List<SmartCareReminder> reminders;
  final List<SmartCareHealthRecord> recentRecords;

  int get upcomingVaccinationCount =>
      vaccinations.where((item) => item.nextDueStatus == 'UPCOMING').length;

  int get overdueVaccinationCount =>
      vaccinations.where((item) => item.nextDueStatus == 'OVERDUE').length;

  int get activeTreatmentCount {
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    return treatments.where((treatment) {
      final started = DateTime.utc(
        treatment.startedOn.year,
        treatment.startedOn.month,
        treatment.startedOn.day,
      );
      final ended = treatment.endedOn;
      return !started.isAfter(today) &&
          (ended == null || !ended.isBefore(today));
    }).length;
  }

  int get upcomingVeterinaryAppointmentCount => reminders
      .where(
        (reminder) =>
            reminder.reminderType == 'VETERINARY_APPOINTMENT' &&
            reminder.status == 'PENDING',
      )
      .length;

  int get upcomingReminderCount =>
      reminders.where((reminder) => reminder.status == 'PENDING').length;

  int get overdueReminderCount =>
      reminders.where((reminder) => reminder.status == 'OVERDUE').length;
}

class SmartCareDashboardController extends ChangeNotifier {
  SmartCareDashboardController({
    required this.farmApiClient,
    required this._monitoringApiClient,
    required SmartCareApiClient smartCareApiClient,
    required this.herdGuardianApiClient,
    required this.currentUserId,
    int pageSize = 100,
  }) : apiClient = smartCareApiClient,
       _pageSize = pageSize {
    if (pageSize < 1 || pageSize > 100) {
      throw ArgumentError.value(pageSize, 'pageSize');
    }
  }

  final FarmApiClient farmApiClient;
  final MonitoringApiClient _monitoringApiClient;
  final SmartCareApiClient apiClient;
  final HerdGuardianApiClient herdGuardianApiClient;
  final int Function() currentUserId;
  final int _pageSize;

  List<FarmResponse> farms = const [];
  FarmResponse? selectedFarm;
  FarmMemberResponse? currentMember;
  List<SmartCareAnimalOverview> animals = const [];
  bool isLoading = false;
  bool isRefreshing = false;
  String? failureMessage;
  int _requestId = 0;
  bool _disposed = false;

  bool get canWrite =>
      const {'OWNER', 'ADMIN', 'STAFF'}.contains(currentMember?.role);

  int get animalsWithProfiles =>
      animals.where((item) => item.profile != null).length;

  int get upcomingVaccinations =>
      animals.fold(0, (total, item) => total + item.upcomingVaccinationCount);

  int get overdueVaccinations =>
      animals.fold(0, (total, item) => total + item.overdueVaccinationCount);

  int get activeTreatments =>
      animals.fold(0, (total, item) => total + item.activeTreatmentCount);

  int get upcomingVeterinaryAppointments => animals.fold(
    0,
    (total, item) => total + item.upcomingVeterinaryAppointmentCount,
  );

  int get upcomingReminders =>
      animals.fold(0, (total, item) => total + item.upcomingReminderCount);

  int get overdueReminders =>
      animals.fold(0, (total, item) => total + item.overdueReminderCount);

  Future<void> load() async {
    final requestId = ++_requestId;
    isLoading = true;
    isRefreshing = false;
    failureMessage = null;
    _notify();
    try {
      final loadedFarms = await _loadFarms();
      if (!_isCurrent(requestId)) {
        return;
      }
      farms = List.unmodifiable(loadedFarms);
      if (loadedFarms.isEmpty) {
        selectedFarm = null;
        currentMember = null;
        animals = const [];
        isLoading = false;
        _notify();
        return;
      }

      final preferredFarm = selectedFarm == null
          ? loadedFarms.first
          : loadedFarms
                    .where((farm) => farm.id == selectedFarm!.id)
                    .firstOrNull ??
                loadedFarms.first;
      await _loadFarmData(preferredFarm, requestId);
    } on FarmApiException catch (error) {
      _setFailure(error.message, requestId);
    } on MonitoringApiException catch (error) {
      _setFailure(error.message, requestId);
    } on SmartCareApiException catch (error) {
      _setFailure(error.message, requestId);
    }
  }

  Future<void> selectFarm(int farmId) async {
    final farm = farms.where((item) => item.id == farmId).firstOrNull;
    if (farm == null) {
      throw ArgumentError.value(farmId, 'farmId', 'Farm is not available');
    }
    if (selectedFarm?.id == farmId && !isLoading) {
      return;
    }
    final requestId = ++_requestId;
    isLoading = true;
    isRefreshing = false;
    selectedFarm = farm;
    currentMember = null;
    animals = const [];
    failureMessage = null;
    _notify();
    try {
      await _loadFarmData(farm, requestId);
    } on FarmApiException catch (error) {
      _setFailure(error.message, requestId);
    } on MonitoringApiException catch (error) {
      _setFailure(error.message, requestId);
    } on SmartCareApiException catch (error) {
      _setFailure(error.message, requestId);
    }
  }

  Future<void> refresh() async {
    final farm = selectedFarm;
    if (farm == null) {
      await load();
      return;
    }
    final requestId = ++_requestId;
    isRefreshing = true;
    isLoading = false;
    failureMessage = null;
    _notify();
    try {
      await _loadFarmData(farm, requestId);
    } on FarmApiException catch (error) {
      _setFailure(error.message, requestId);
    } on MonitoringApiException catch (error) {
      _setFailure(error.message, requestId);
    } on SmartCareApiException catch (error) {
      _setFailure(error.message, requestId);
    }
  }

  Future<void> _loadFarmData(FarmResponse farm, int requestId) async {
    selectedFarm = farm;
    final roleFuture = farmApiClient.getMember(
      farmId: farm.id,
      memberUserId: currentUserId(),
    );
    final animalFuture = _loadAnimals(farm.id);
    final results = await Future.wait<Object>([roleFuture, animalFuture]);
    if (!_isCurrent(requestId)) {
      return;
    }
    final member = results[0] as FarmMemberResponse;
    final loadedAnimals = results[1] as List<AnimalResponse>;
    currentMember = member;
    final overview = <SmartCareAnimalOverview>[];
    for (var start = 0; start < loadedAnimals.length; start += 5) {
      final end = start + 5 < loadedAnimals.length
          ? start + 5
          : loadedAnimals.length;
      final batch = await Future.wait(
        loadedAnimals
            .sublist(start, end)
            .map((animal) => _loadAnimalOverview(farm.id, animal)),
      );
      if (!_isCurrent(requestId)) {
        return;
      }
      overview.addAll(batch);
    }

    animals = List.unmodifiable(overview);
    isLoading = false;
    isRefreshing = false;
    failureMessage = null;
    _notify();
  }

  Future<List<FarmResponse>> _loadFarms() async {
    final first = await farmApiClient.listFarms(page: 0, size: _pageSize);
    final result = [...first.content];
    for (var page = 1; page < first.totalPages; page++) {
      final next = await farmApiClient.listFarms(page: page, size: _pageSize);
      result.addAll(next.content);
    }
    return result;
  }

  Future<List<AnimalResponse>> _loadAnimals(int farmId) async {
    final first = await _monitoringApiClient.listAnimals(
      farmId: farmId,
      page: 0,
      size: _pageSize,
    );
    final result = [...first.content];
    for (var page = 1; page < first.totalPages; page++) {
      final next = await _monitoringApiClient.listAnimals(
        farmId: farmId,
        page: page,
        size: _pageSize,
      );
      result.addAll(next.content);
    }
    return result;
  }

  Future<SmartCareAnimalOverview> _loadAnimalOverview(
    int farmId,
    AnimalResponse animal,
  ) async {
    final recordsFuture = apiClient.listHealthRecords(
      farmId: farmId,
      animalId: animal.id,
      page: 0,
      size: 5,
    );
    final results = await Future.wait<Object?>([
      apiClient.getProfile(farmId: farmId, animalId: animal.id),
      _collectPages(
        (page) => apiClient.listVaccinations(
          farmId: farmId,
          animalId: animal.id,
          page: page,
          size: _pageSize,
        ),
      ),
      _collectPages(
        (page) => apiClient.listTreatments(
          farmId: farmId,
          animalId: animal.id,
          page: page,
          size: _pageSize,
        ),
      ),
      _collectPages(
        (page) => apiClient.listReminders(
          farmId: farmId,
          animalId: animal.id,
          page: page,
          size: _pageSize,
        ),
      ),
      recordsFuture,
    ]);

    final recent = results[4] as SmartCarePage<SmartCareHealthRecord>;
    return SmartCareAnimalOverview(
      animal: animal,
      profile: results[0] as SmartCareHealthProfile?,
      vaccinations: List.unmodifiable(results[1] as List<SmartCareVaccination>),
      treatments: List.unmodifiable(results[2] as List<SmartCareTreatment>),
      reminders: List.unmodifiable(results[3] as List<SmartCareReminder>),
      recentRecords: List.unmodifiable(recent.content),
    );
  }

  Future<List<T>> _collectPages<T>(
    Future<SmartCarePage<T>> Function(int page) loadPage,
  ) async {
    final first = await loadPage(0);
    final result = [...first.content];
    for (var page = 1; page < first.totalPages; page++) {
      final next = await loadPage(page);
      result.addAll(next.content);
    }
    return result;
  }

  void _setFailure(String message, int requestId) {
    if (!_isCurrent(requestId)) {
      return;
    }
    failureMessage = message;
    isLoading = false;
    isRefreshing = false;
    _notify();
  }

  bool _isCurrent(int requestId) => !_disposed && requestId == _requestId;

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}

class SmartCareAnimalController extends ChangeNotifier {
  SmartCareAnimalController({
    required this.farmId,
    required this.animal,
    required this.farmApiClient,
    required this.apiClient,
    required this.herdGuardianApiClient,
    required this.currentUserId,
  });

  final int farmId;
  final AnimalResponse animal;
  final FarmApiClient farmApiClient;
  final SmartCareApiClient apiClient;
  final HerdGuardianApiClient herdGuardianApiClient;
  final int Function() currentUserId;

  FarmMemberResponse? currentMember;
  SmartCareHealthProfile? profile;
  List<SmartCareHealthRecord> healthRecords = const [];
  List<SmartCareVaccination> vaccinations = const [];
  List<SmartCareTreatment> treatments = const [];
  List<SmartCareVeterinaryVisit> veterinaryVisits = const [];
  List<SmartCareReminder> reminders = const [];
  String? reminderTypeFilter;
  String? reminderStatusFilter;
  bool isLoading = false;
  String? failureMessage;
  int _requestId = 0;
  bool _disposed = false;

  bool get canWrite =>
      const {'OWNER', 'ADMIN', 'STAFF'}.contains(currentMember?.role);

  Future<void> load() async {
    final requestId = ++_requestId;
    isLoading = true;
    failureMessage = null;
    _notify();
    try {
      final results = await Future.wait<Object?>([
        farmApiClient.getMember(farmId: farmId, memberUserId: currentUserId()),
        apiClient.getProfile(farmId: farmId, animalId: animal.id),
        _collectPages(
          (page) => apiClient.listHealthRecords(
            farmId: farmId,
            animalId: animal.id,
            page: page,
            size: 100,
          ),
        ),
        _collectPages(
          (page) => apiClient.listVaccinations(
            farmId: farmId,
            animalId: animal.id,
            page: page,
            size: 100,
          ),
        ),
        _collectPages(
          (page) => apiClient.listTreatments(
            farmId: farmId,
            animalId: animal.id,
            page: page,
            size: 100,
          ),
        ),
        _collectPages(
          (page) => apiClient.listVeterinaryVisits(
            farmId: farmId,
            animalId: animal.id,
            page: page,
            size: 100,
          ),
        ),
        _loadReminders(),
      ]);
      if (!_isCurrent(requestId)) {
        return;
      }
      currentMember = results[0] as FarmMemberResponse;
      profile = results[1] as SmartCareHealthProfile?;
      healthRecords = List.unmodifiable(
        results[2] as List<SmartCareHealthRecord>,
      );
      vaccinations = List.unmodifiable(
        results[3] as List<SmartCareVaccination>,
      );
      treatments = List.unmodifiable(results[4] as List<SmartCareTreatment>);
      veterinaryVisits = List.unmodifiable(
        results[5] as List<SmartCareVeterinaryVisit>,
      );
      reminders = List.unmodifiable(results[6] as List<SmartCareReminder>);
      isLoading = false;
      failureMessage = null;
      _notify();
    } on FarmApiException catch (error) {
      _setFailure(error.message, requestId);
    } on SmartCareApiException catch (error) {
      _setFailure(error.message, requestId);
    }
  }

  Future<void> refresh() => load();

  Future<void> setReminderFilters({String? type, String? status}) async {
    reminderTypeFilter = type;
    reminderStatusFilter = status;
    final requestId = ++_requestId;
    failureMessage = null;
    _notify();
    try {
      final loaded = await _loadReminders();
      if (!_isCurrent(requestId)) {
        return;
      }
      reminders = List.unmodifiable(loaded);
      _notify();
    } on SmartCareApiException catch (error) {
      _setFailure(error.message, requestId);
    }
  }

  Future<List<SmartCareReminder>> _loadReminders() => _collectPages(
    (page) => apiClient.listReminders(
      farmId: farmId,
      animalId: animal.id,
      reminderType: reminderTypeFilter,
      status: reminderStatusFilter,
      page: page,
      size: 100,
    ),
  );

  Future<List<T>> _collectPages<T>(
    Future<SmartCarePage<T>> Function(int page) loadPage,
  ) async {
    final first = await loadPage(0);
    final result = [...first.content];
    for (var page = 1; page < first.totalPages; page++) {
      final next = await loadPage(page);
      result.addAll(next.content);
    }
    return result;
  }

  void _setFailure(String message, int requestId) {
    if (!_isCurrent(requestId)) {
      return;
    }
    failureMessage = message;
    isLoading = false;
    _notify();
  }

  bool _isCurrent(int requestId) => !_disposed && requestId == _requestId;

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
