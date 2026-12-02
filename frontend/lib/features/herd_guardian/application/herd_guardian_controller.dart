import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../farms/data/farm_api_client.dart';
import '../../farms/data/farm_models.dart';
import '../data/herd_guardian_api_client.dart';
import '../data/herd_guardian_models.dart';

enum HerdGuardianFailureKind {
  unauthorized,
  forbidden,
  network,
  server,
  request,
}

class HerdGuardianFailure {
  const HerdGuardianFailure({required this.kind, required this.message});

  final HerdGuardianFailureKind kind;
  final String message;

  factory HerdGuardianFailure.fromStatus(String message, int? statusCode) {
    final kind = switch (statusCode) {
      401 => HerdGuardianFailureKind.unauthorized,
      403 => HerdGuardianFailureKind.forbidden,
      null => HerdGuardianFailureKind.network,
      >= 500 => HerdGuardianFailureKind.server,
      _ => HerdGuardianFailureKind.request,
    };
    return HerdGuardianFailure(kind: kind, message: message);
  }
}

class HerdGuardianController extends ChangeNotifier {
  HerdGuardianController(
    this._apiClient,
    this._farmApiClient,
    this._currentUserId,
  );

  final HerdGuardianApiClient _apiClient;
  final FarmApiClient _farmApiClient;
  final int Function() _currentUserId;

  int? farmId;
  int? selectedAnimalId;
  FarmMemberResponse? currentMember;
  AnimalBaselineResponse? baseline;
  HerdGuardianPageResponse<HerdGuardianDetectionResponse>? detections;
  HerdGuardianPageResponse<HerdGuardianMlAssessmentResponse>?
  mlAssessmentHistory;
  final Map<int, HerdGuardianMlAssessmentResponse?> mlAssessments = {};
  final Set<int> loadingMlAssessments = {};
  final Map<int, HerdGuardianFailure> mlAssessmentFailures = {};
  HerdGuardianPageResponse<HerdGuardianAlertResponse>? activeAlerts;
  HerdGuardianAlertResponse? alertDetail;
  HerdGuardianPageResponse<HerdGuardianDetectionResponse>? alertEvidence;
  HerdGuardianPageResponse<SmartResponseNotificationResponse>?
  smartResponseNotifications;
  HerdGuardianPageResponse<SmartResponseNotificationResponse>?
  alertNotificationHistory;
  HerdGuardianFailure? roleFailure;
  HerdGuardianFailure? baselineFailure;
  HerdGuardianFailure? detectionsFailure;
  HerdGuardianFailure? mlAssessmentHistoryFailure;
  HerdGuardianFailure? alertsFailure;
  HerdGuardianFailure? alertDetailFailure;
  HerdGuardianFailure? evidenceFailure;
  HerdGuardianFailure? actionFailure;
  HerdGuardianFailure? smartResponseNotificationsFailure;
  HerdGuardianFailure? notificationHistoryFailure;
  HerdGuardianFailure? notificationActionFailure;
  bool isLoadingRole = false;
  bool isLoadingBaseline = false;
  bool isLoadingDetections = false;
  bool isLoadingMlAssessmentHistory = false;
  bool isLoadingAlerts = false;
  bool isLoadingAlertDetail = false;
  bool isLoadingEvidence = false;
  bool isLoadingSmartResponseNotifications = false;
  bool isLoadingNotificationHistory = false;
  bool isMarkingNotificationRead = false;
  bool isActingOnAlert = false;
  int detectionPage = 0;
  int mlAssessmentHistoryPage = 0;
  int? mlAssessmentHistoryAnimalId;
  String? mlAssessmentHistoryStatus;
  DateTime? mlAssessmentHistoryFrom;
  DateTime? mlAssessmentHistoryTo;
  int alertPage = 0;
  int evidencePage = 0;
  int smartResponseNotificationPage = 0;
  int notificationHistoryPage = 0;

  int _farmRequestId = 0;
  int _baselineRequestId = 0;
  int _detectionRequestId = 0;
  int _mlAssessmentHistoryRequestId = 0;
  int _alertRequestId = 0;
  int _detailRequestId = 0;
  int _evidenceRequestId = 0;
  int _actionRequestId = 0;
  int _notificationsRequestId = 0;
  int _notificationHistoryRequestId = 0;
  int _notificationActionRequestId = 0;
  int _mlAssessmentFarmRequestId = 0;
  bool _disposed = false;

  bool get canRespondToAlerts =>
      const {'OWNER', 'ADMIN', 'STAFF'}.contains(currentMember?.role);

  Future<void> loadFarm(int requestedFarmId, {int? initialAnimalId}) async {
    if (requestedFarmId <= 0) {
      throw ArgumentError.value(requestedFarmId, 'requestedFarmId');
    }

    final farmChanged = farmId != requestedFarmId;
    final requestId = ++_farmRequestId;
    _baselineRequestId++;
    _detectionRequestId++;
    _detailRequestId++;
    _evidenceRequestId++;
    _actionRequestId++;
    _notificationHistoryRequestId++;
    _notificationActionRequestId++;
    _mlAssessmentFarmRequestId++;
    final historyRequestId = ++_mlAssessmentHistoryRequestId;
    farmId = requestedFarmId;
    if (farmChanged) {
      mlAssessmentHistoryAnimalId = null;
      mlAssessmentHistoryStatus = null;
      mlAssessmentHistoryFrom = null;
      mlAssessmentHistoryTo = null;
    }
    selectedAnimalId = initialAnimalId;
    currentMember = null;
    baseline = null;
    detections = null;
    mlAssessmentHistory = null;
    mlAssessments.clear();
    loadingMlAssessments.clear();
    mlAssessmentFailures.clear();
    activeAlerts = null;
    alertDetail = null;
    alertEvidence = null;
    smartResponseNotifications = null;
    alertNotificationHistory = null;
    roleFailure = null;
    baselineFailure = null;
    detectionsFailure = null;
    mlAssessmentHistoryFailure = null;
    alertsFailure = null;
    alertDetailFailure = null;
    evidenceFailure = null;
    actionFailure = null;
    smartResponseNotificationsFailure = null;
    notificationHistoryFailure = null;
    notificationActionFailure = null;
    isLoadingRole = true;
    isLoadingBaseline = false;
    isLoadingDetections = true;
    isLoadingMlAssessmentHistory = true;
    isLoadingAlerts = true;
    isLoadingAlertDetail = false;
    isLoadingEvidence = false;
    isLoadingSmartResponseNotifications = true;
    isLoadingNotificationHistory = false;
    isMarkingNotificationRead = false;
    isActingOnAlert = false;
    detectionPage = 0;
    mlAssessmentHistoryPage = 0;
    alertPage = 0;
    evidencePage = 0;
    smartResponseNotificationPage = 0;
    notificationHistoryPage = 0;
    _notify();

    await Future.wait([
      _loadMember(requestId, requestedFarmId),
      _loadAlerts(requestId, requestedFarmId, 0),
      _loadDetections(requestId, requestedFarmId, initialAnimalId, 0),
      _loadMlAssessmentHistory(requestId, historyRequestId, requestedFarmId, 0),
      _loadSmartResponseNotifications(requestId, requestedFarmId, 0),
    ]);
  }

  Future<void> selectAnimal(int animalId) async {
    final selectedFarmId = farmId;
    if (selectedFarmId == null || animalId <= 0) {
      return;
    }
    selectedAnimalId = animalId;
    baseline = null;
    baselineFailure = null;
    detections = null;
    detectionsFailure = null;
    detectionPage = 0;
    _notify();
    await Future.wait([
      loadBaseline(),
      loadDetections(animalId: animalId, page: 0),
    ]);
  }

  Future<void> loadBaseline() async {
    final selectedFarmId = farmId;
    final animalId = selectedAnimalId;
    if (selectedFarmId == null || animalId == null) {
      return;
    }
    final requestId = ++_baselineRequestId;
    isLoadingBaseline = true;
    baselineFailure = null;
    _notify();
    try {
      final response = await _apiClient.getAnimalBaseline(
        farmId: selectedFarmId,
        animalId: animalId,
      );
      if (_isCurrentFarm(selectedFarmId) &&
          requestId == _baselineRequestId &&
          animalId == selectedAnimalId) {
        baseline = response;
      }
    } on HerdGuardianApiException catch (exception) {
      if (_isCurrentFarm(selectedFarmId) &&
          requestId == _baselineRequestId &&
          animalId == selectedAnimalId) {
        baselineFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (_isCurrentFarm(selectedFarmId) &&
          requestId == _baselineRequestId &&
          animalId == selectedAnimalId) {
        isLoadingBaseline = false;
        _notify();
      }
    }
  }

  Future<void> loadDetections({int? animalId, int page = 0}) async {
    final selectedFarmId = farmId;
    if (selectedFarmId == null) {
      return;
    }
    final requestId = ++_detectionRequestId;
    detectionPage = page;
    isLoadingDetections = true;
    detectionsFailure = null;
    _notify();
    try {
      final response = await _apiClient.listDetections(
        farmId: selectedFarmId,
        animalId: animalId,
        page: page,
      );
      if (_isCurrentFarm(selectedFarmId) &&
          requestId == _detectionRequestId &&
          animalId == selectedAnimalId) {
        detections = response;
        detectionPage = response.page;
        unawaited(_loadMissingMlAssessments(response.content));
      }
    } on HerdGuardianApiException catch (exception) {
      if (_isCurrentFarm(selectedFarmId) && requestId == _detectionRequestId) {
        detectionsFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (_isCurrentFarm(selectedFarmId) && requestId == _detectionRequestId) {
        isLoadingDetections = false;
        _notify();
      }
    }
  }

  Future<void> updateMlAssessmentHistoryFilters({
    required int? animalId,
    required String? status,
    required DateTime? from,
    required DateTime? to,
  }) async {
    mlAssessmentHistoryAnimalId = animalId;
    mlAssessmentHistoryStatus = status;
    mlAssessmentHistoryFrom = from;
    mlAssessmentHistoryTo = to;
    await loadMlAssessmentHistory(page: 0);
  }

  Future<void> loadMlAssessmentHistory({int page = 0}) async {
    final selectedFarmId = farmId;
    if (selectedFarmId == null || page < 0) {
      return;
    }
    final farmRequestId = _farmRequestId;
    final requestId = ++_mlAssessmentHistoryRequestId;
    await _loadMlAssessmentHistory(
      farmRequestId,
      requestId,
      selectedFarmId,
      page,
    );
  }

  Future<void> loadMlAssessmentHistoryPage(int page) {
    final response = mlAssessmentHistory;
    if (response == null ||
        page < 0 ||
        page >= response.totalPages ||
        isLoadingMlAssessmentHistory) {
      return Future<void>.value();
    }
    return loadMlAssessmentHistory(page: page);
  }

  Future<void> loadActiveAlerts({int page = 0}) async {
    final selectedFarmId = farmId;
    if (selectedFarmId == null) {
      return;
    }
    await _loadAlerts(_farmRequestId, selectedFarmId, page);
  }

  Future<void> loadDetectionPage(int page) {
    final response = detections;
    if (response == null ||
        page < 0 ||
        page >= response.totalPages ||
        isLoadingDetections) {
      return Future<void>.value();
    }
    return loadDetections(animalId: selectedAnimalId, page: page);
  }

  HerdGuardianMlAssessmentResponse? mlAssessmentFor(
    HerdGuardianDetectionResponse detection,
  ) => detection.mlAssessment ?? mlAssessments[detection.readingId];

  Future<void> loadMlAssessment(int readingId, {bool retry = false}) async {
    final selectedFarmId = farmId;
    if (selectedFarmId == null ||
        readingId <= 0 ||
        loadingMlAssessments.contains(readingId) ||
        (!retry && mlAssessments.containsKey(readingId))) {
      return;
    }

    final farmRequestId = _mlAssessmentFarmRequestId;
    loadingMlAssessments.add(readingId);
    mlAssessmentFailures.remove(readingId);
    _notify();
    try {
      final assessment = await _apiClient.getMlAssessment(
        farmId: selectedFarmId,
        readingId: readingId,
      );
      if (farmRequestId == _mlAssessmentFarmRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        mlAssessments[readingId] = assessment;
      }
    } on HerdGuardianApiException catch (exception) {
      if (farmRequestId == _mlAssessmentFarmRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        if (exception.statusCode == 404) {
          mlAssessments[readingId] = null;
        } else {
          mlAssessmentFailures[readingId] = HerdGuardianFailure.fromStatus(
            exception.message,
            exception.statusCode,
          );
        }
      }
    } finally {
      if (farmRequestId == _mlAssessmentFarmRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        loadingMlAssessments.remove(readingId);
        _notify();
      }
    }
  }

  Future<void> loadAlertPage(int page) {
    final response = activeAlerts;
    if (response == null ||
        page < 0 ||
        page >= response.totalPages ||
        isLoadingAlerts) {
      return Future<void>.value();
    }
    return loadActiveAlerts(page: page);
  }

  Future<void> loadAlertDetail(int alertId) async {
    final selectedFarmId = farmId;
    if (selectedFarmId == null || alertId <= 0) {
      return;
    }
    final requestId = ++_detailRequestId;
    alertDetail = null;
    alertEvidence = null;
    alertNotificationHistory = null;
    alertDetailFailure = null;
    evidenceFailure = null;
    notificationHistoryFailure = null;
    isLoadingAlertDetail = true;
    isLoadingEvidence = true;
    isLoadingNotificationHistory = canRespondToAlerts;
    evidencePage = 0;
    notificationHistoryPage = 0;
    _notify();
    await Future.wait([
      _loadAlertDetail(requestId, selectedFarmId, alertId),
      _loadEvidence(requestId, selectedFarmId, alertId, 0),
      if (canRespondToAlerts)
        _loadAlertNotificationHistory(requestId, selectedFarmId, alertId, 0),
    ]);
  }

  Future<void> loadEvidencePage(int page) {
    final alert = alertDetail;
    final evidence = alertEvidence;
    if (alert == null ||
        evidence == null ||
        page < 0 ||
        page >= evidence.totalPages ||
        isLoadingEvidence) {
      return Future<void>.value();
    }
    return _loadEvidence(_detailRequestId, alert.farmId, alert.alertId, page);
  }

  Future<void> loadSmartResponseNotificationPage(int page) {
    final response = smartResponseNotifications;
    final selectedFarmId = farmId;
    if (response == null ||
        selectedFarmId == null ||
        page < 0 ||
        page >= response.totalPages ||
        isLoadingSmartResponseNotifications) {
      return Future<void>.value();
    }
    return _loadSmartResponseNotifications(
      _farmRequestId,
      selectedFarmId,
      page,
    );
  }

  Future<void> loadNotificationHistoryPage(int page) {
    final response = alertNotificationHistory;
    final alert = alertDetail;
    if (!canRespondToAlerts ||
        response == null ||
        alert == null ||
        page < 0 ||
        page >= response.totalPages ||
        isLoadingNotificationHistory) {
      return Future<void>.value();
    }
    return _loadAlertNotificationHistory(
      _detailRequestId,
      alert.farmId,
      alert.alertId,
      page,
    );
  }

  Future<bool> markSmartResponseNotificationRead(int notificationId) async {
    final selectedFarmId = farmId;
    SmartResponseNotificationResponse? notification;
    for (final item
        in smartResponseNotifications?.content ??
            const <SmartResponseNotificationResponse>[]) {
      if (item.notificationId == notificationId) {
        notification = item;
        break;
      }
    }
    if (selectedFarmId == null ||
        notificationId <= 0 ||
        notification == null ||
        notification.channel != 'IN_APP' ||
        notification.readAt != null ||
        isMarkingNotificationRead) {
      return false;
    }
    final requestId = ++_notificationActionRequestId;
    isMarkingNotificationRead = true;
    notificationActionFailure = null;
    _notify();
    try {
      final updated = await _apiClient.markSmartResponseNotificationRead(
        farmId: selectedFarmId,
        notificationId: notificationId,
      );
      final page = smartResponseNotifications;
      if (requestId == _notificationActionRequestId &&
          _isCurrentFarm(selectedFarmId) &&
          page != null) {
        smartResponseNotifications =
            HerdGuardianPageResponse<SmartResponseNotificationResponse>(
              content: page.content
                  .map(
                    (item) =>
                        item.notificationId == notificationId ? updated : item,
                  )
                  .toList(growable: false),
              page: page.page,
              size: page.size,
              totalElements: page.totalElements,
              totalPages: page.totalPages,
              first: page.first,
              last: page.last,
            );
        return true;
      }
      return false;
    } on HerdGuardianApiException catch (exception) {
      if (requestId == _notificationActionRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        notificationActionFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
      return false;
    } finally {
      if (requestId == _notificationActionRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        isMarkingNotificationRead = false;
        _notify();
      }
    }
  }

  Future<bool> acknowledgeAlert({String? note}) =>
      _actOnAlert('acknowledge', note: note);

  Future<bool> resolveAlert({String? note}) =>
      _actOnAlert('resolve', note: note);

  Future<void> refresh() async {
    final selectedFarmId = farmId;
    if (selectedFarmId != null) {
      await loadFarm(selectedFarmId, initialAnimalId: selectedAnimalId);
      if (selectedAnimalId != null) {
        await loadBaseline();
      }
    }
  }

  Future<void> _loadMember(int requestId, int selectedFarmId) async {
    try {
      final member = await _farmApiClient.getMember(
        farmId: selectedFarmId,
        memberUserId: _currentUserId(),
      );
      if (requestId == _farmRequestId && _isCurrentFarm(selectedFarmId)) {
        currentMember = member;
        final alert = alertDetail;
        if (canRespondToAlerts &&
            alert != null &&
            alertNotificationHistory == null) {
          unawaited(
            _loadAlertNotificationHistory(
              _detailRequestId,
              selectedFarmId,
              alert.alertId,
              0,
            ),
          );
        }
      }
    } on FarmApiException catch (exception) {
      if (requestId == _farmRequestId && _isCurrentFarm(selectedFarmId)) {
        roleFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _farmRequestId && _isCurrentFarm(selectedFarmId)) {
        isLoadingRole = false;
        _notify();
      }
    }
  }

  Future<void> _loadMissingMlAssessments(
    Iterable<HerdGuardianDetectionResponse> detections,
  ) async {
    for (final detection in detections) {
      if (detection.mlAssessment == null &&
          !mlAssessments.containsKey(detection.readingId) &&
          !loadingMlAssessments.contains(detection.readingId)) {
        unawaited(loadMlAssessment(detection.readingId));
      }
    }
  }

  Future<void> _loadAlerts(int requestId, int selectedFarmId, int page) async {
    final localRequestId = ++_alertRequestId;
    alertPage = page;
    isLoadingAlerts = true;
    alertsFailure = null;
    _notify();
    try {
      final response = await _apiClient.listActiveAlerts(
        farmId: selectedFarmId,
        page: page,
      );
      if (requestId == _farmRequestId &&
          localRequestId == _alertRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        activeAlerts = response;
        alertPage = response.page;
      }
    } on HerdGuardianApiException catch (exception) {
      if (requestId == _farmRequestId &&
          localRequestId == _alertRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        alertsFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _farmRequestId &&
          localRequestId == _alertRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        isLoadingAlerts = false;
        _notify();
      }
    }
  }

  Future<void> _loadSmartResponseNotifications(
    int farmRequestId,
    int selectedFarmId,
    int page,
  ) async {
    final requestId = ++_notificationsRequestId;
    smartResponseNotificationPage = page;
    isLoadingSmartResponseNotifications = true;
    smartResponseNotificationsFailure = null;
    _notify();
    try {
      final response = await _apiClient.listSmartResponseNotifications(
        farmId: selectedFarmId,
        page: page,
      );
      if (farmRequestId == _farmRequestId &&
          requestId == _notificationsRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        smartResponseNotifications = response;
        smartResponseNotificationPage = response.page;
      }
    } on HerdGuardianApiException catch (exception) {
      if (farmRequestId == _farmRequestId &&
          requestId == _notificationsRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        smartResponseNotificationsFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (farmRequestId == _farmRequestId &&
          requestId == _notificationsRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        isLoadingSmartResponseNotifications = false;
        _notify();
      }
    }
  }

  Future<void> _loadAlertNotificationHistory(
    int detailRequestId,
    int selectedFarmId,
    int alertId,
    int page,
  ) async {
    final requestId = ++_notificationHistoryRequestId;
    notificationHistoryPage = page;
    isLoadingNotificationHistory = true;
    notificationHistoryFailure = null;
    _notify();
    try {
      final response = await _apiClient.listAlertNotificationHistory(
        farmId: selectedFarmId,
        alertId: alertId,
        page: page,
      );
      if (detailRequestId == _detailRequestId &&
          requestId == _notificationHistoryRequestId &&
          _isCurrentFarm(selectedFarmId) &&
          (alertDetail == null || alertDetail?.alertId == alertId)) {
        alertNotificationHistory = response;
        notificationHistoryPage = response.page;
      }
    } on HerdGuardianApiException catch (exception) {
      if (detailRequestId == _detailRequestId &&
          requestId == _notificationHistoryRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        notificationHistoryFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (detailRequestId == _detailRequestId &&
          requestId == _notificationHistoryRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        isLoadingNotificationHistory = false;
        _notify();
      }
    }
  }

  Future<void> _loadAlertDetail(
    int requestId,
    int selectedFarmId,
    int alertId,
  ) async {
    try {
      final response = await _apiClient.getAlert(
        farmId: selectedFarmId,
        alertId: alertId,
      );
      if (requestId == _detailRequestId && _isCurrentFarm(selectedFarmId)) {
        alertDetail = response;
        unawaited(_loadMissingMlAssessments([response.evidence]));
      }
    } on HerdGuardianApiException catch (exception) {
      if (requestId == _detailRequestId && _isCurrentFarm(selectedFarmId)) {
        alertDetailFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _detailRequestId && _isCurrentFarm(selectedFarmId)) {
        isLoadingAlertDetail = false;
        _notify();
      }
    }
  }

  Future<void> _loadEvidence(
    int requestId,
    int selectedFarmId,
    int alertId,
    int page,
  ) async {
    final evidenceRequestId = ++_evidenceRequestId;
    evidencePage = page;
    isLoadingEvidence = true;
    evidenceFailure = null;
    _notify();
    try {
      final response = await _apiClient.getAlertEvidence(
        farmId: selectedFarmId,
        alertId: alertId,
        page: page,
      );
      if (requestId == _detailRequestId &&
          evidenceRequestId == _evidenceRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        alertEvidence = response;
        evidencePage = response.page;
        unawaited(_loadMissingMlAssessments(response.content));
      }
    } on HerdGuardianApiException catch (exception) {
      if (requestId == _detailRequestId &&
          evidenceRequestId == _evidenceRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        evidenceFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _detailRequestId &&
          evidenceRequestId == _evidenceRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        isLoadingEvidence = false;
        _notify();
      }
    }
  }

  Future<bool> _actOnAlert(String action, {String? note}) async {
    final selectedFarmId = farmId;
    final alert = alertDetail;
    if (selectedFarmId == null || alert == null) {
      return false;
    }
    if (!canRespondToAlerts) {
      actionFailure = const HerdGuardianFailure(
        kind: HerdGuardianFailureKind.forbidden,
        message: 'Your farm role does not allow alert actions.',
      );
      _notify();
      return false;
    }
    final requestId = ++_actionRequestId;
    isActingOnAlert = true;
    actionFailure = null;
    _notify();
    try {
      final response = action == 'acknowledge'
          ? await _apiClient.acknowledgeAlert(
              farmId: selectedFarmId,
              alertId: alert.alertId,
              note: note,
            )
          : await _apiClient.resolveAlert(
              farmId: selectedFarmId,
              alertId: alert.alertId,
              note: note,
            );
      if (requestId == _actionRequestId &&
          _isCurrentFarm(selectedFarmId) &&
          alertDetail?.alertId == alert.alertId) {
        alertDetail = response;
        unawaited(loadActiveAlerts());
        unawaited(
          _loadAlertNotificationHistory(
            _detailRequestId,
            selectedFarmId,
            alert.alertId,
            notificationHistoryPage,
          ),
        );
        unawaited(
          _loadSmartResponseNotifications(
            _farmRequestId,
            selectedFarmId,
            smartResponseNotificationPage,
          ),
        );
        return true;
      }
      return false;
    } on HerdGuardianApiException catch (exception) {
      if (requestId == _actionRequestId && _isCurrentFarm(selectedFarmId)) {
        actionFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
      return false;
    } finally {
      if (requestId == _actionRequestId && _isCurrentFarm(selectedFarmId)) {
        isActingOnAlert = false;
        _notify();
      }
    }
  }

  Future<void> _loadDetections(
    int requestId,
    int selectedFarmId,
    int? animalId,
    int page,
  ) async {
    try {
      final response = await _apiClient.listDetections(
        farmId: selectedFarmId,
        animalId: animalId,
        page: page,
      );
      if (requestId == _farmRequestId &&
          _isCurrentFarm(selectedFarmId) &&
          animalId == selectedAnimalId) {
        detections = response;
        detectionPage = response.page;
      }
    } on HerdGuardianApiException catch (exception) {
      if (requestId == _farmRequestId &&
          _isCurrentFarm(selectedFarmId) &&
          animalId == selectedAnimalId) {
        detectionsFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (requestId == _farmRequestId &&
          _isCurrentFarm(selectedFarmId) &&
          animalId == selectedAnimalId) {
        isLoadingDetections = false;
        _notify();
      }
    }
  }

  Future<void> _loadMlAssessmentHistory(
    int farmRequestId,
    int requestId,
    int selectedFarmId,
    int page,
  ) async {
    mlAssessmentHistoryPage = page;
    isLoadingMlAssessmentHistory = true;
    mlAssessmentHistoryFailure = null;
    _notify();
    try {
      final response = await _apiClient.listMlAssessments(
        farmId: selectedFarmId,
        animalId: mlAssessmentHistoryAnimalId,
        status: mlAssessmentHistoryStatus,
        from: mlAssessmentHistoryFrom,
        to: mlAssessmentHistoryTo,
        page: page,
      );
      if (farmRequestId == _farmRequestId &&
          requestId == _mlAssessmentHistoryRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        mlAssessmentHistory = response;
        mlAssessmentHistoryPage = response.page;
      }
    } on HerdGuardianApiException catch (exception) {
      if (farmRequestId == _farmRequestId &&
          requestId == _mlAssessmentHistoryRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        mlAssessmentHistoryFailure = HerdGuardianFailure.fromStatus(
          exception.message,
          exception.statusCode,
        );
      }
    } finally {
      if (farmRequestId == _farmRequestId &&
          requestId == _mlAssessmentHistoryRequestId &&
          _isCurrentFarm(selectedFarmId)) {
        isLoadingMlAssessmentHistory = false;
        _notify();
      }
    }
  }

  bool _isCurrentFarm(int requestedFarmId) => farmId == requestedFarmId;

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
