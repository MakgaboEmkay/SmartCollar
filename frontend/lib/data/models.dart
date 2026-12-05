typedef JsonMap = Map<String, dynamic>;

JsonMap jsonMap(Object? value, String field) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw FormatException('Expected an object for $field.');
}

List<Object?> jsonList(Object? value, String field) {
  if (value is List) return value.cast<Object?>();
  throw FormatException('Expected a list for $field.');
}

String? optionalString(Object? value) => value?.toString();

DateTime? optionalDate(Object? value) => switch (value) {
      null => null,
      DateTime date => date.toUtc(),
      String text => DateTime.parse(text).toUtc(),
      _ => throw const FormatException('Expected an ISO-8601 timestamp.'),
    };

double? optionalDouble(Object? value) =>
    value == null ? null : (value as num).toDouble();

int? optionalInt(Object? value) =>
    value == null ? null : (value as num).toInt();

class Farm {
  const Farm({required this.id, required this.name});

  final int id;
  final String name;

  factory Farm.fromJson(Object? value) {
    final map = jsonMap(value, 'farm');
    return Farm(id: (map['id'] as num).toInt(), name: map['name'] as String);
  }
}

class Animal {
  const Animal({
    required this.id,
    required this.farmId,
    required this.tagIdentifier,
    this.name,
    this.species,
    this.breed,
  });

  final int id;
  final int farmId;
  final String tagIdentifier;
  final String? name;
  final String? species;
  final String? breed;

  factory Animal.fromJson(Object? value) {
    final map = jsonMap(value, 'animal');
    return Animal(
      id: (map['id'] as num).toInt(),
      farmId: (map['farmId'] as num).toInt(),
      tagIdentifier: map['tagIdentifier'] as String,
      name: optionalString(map['name']),
      species: optionalString(map['species']),
      breed: optionalString(map['breed']),
    );
  }
}

class Telemetry {
  const Telemetry({
    this.measuredAt,
    this.receivedAt,
    this.gpsLatitude,
    this.gpsLongitude,
    this.gpsFixStatus,
    this.activityPercent,
    this.movementState,
    this.heartbeatBpm,
    this.movementSteps,
    this.temperatureC,
    this.batteryPercent,
    this.batteryCondition,
    this.loraCommunicationStatus,
    this.loraRssiDbm,
    this.esp32Status,
    this.dataOrigin,
  });

  final DateTime? measuredAt;
  final DateTime? receivedAt;
  final double? gpsLatitude;
  final double? gpsLongitude;
  final String? gpsFixStatus;
  final double? activityPercent;
  final String? movementState;
  final int? heartbeatBpm;
  final int? movementSteps;
  final double? temperatureC;
  final double? batteryPercent;
  final String? batteryCondition;
  final String? loraCommunicationStatus;
  final int? loraRssiDbm;
  final String? esp32Status;
  final String? dataOrigin;

  factory Telemetry.fromJson(Object? value) {
    final map = jsonMap(value, 'telemetry');
    return Telemetry(
      measuredAt: optionalDate(map['measuredAt']),
      receivedAt: optionalDate(map['receivedAt']),
      gpsLatitude: optionalDouble(map['gpsLatitude']),
      gpsLongitude: optionalDouble(map['gpsLongitude']),
      gpsFixStatus: optionalString(map['gpsFixStatus']),
      activityPercent: optionalDouble(map['activityPercent']),
      movementState: optionalString(map['movementState']),
      heartbeatBpm: optionalInt(map['heartbeatBpm']),
      movementSteps: optionalInt(map['movementSteps']),
      temperatureC: optionalDouble(map['temperatureC']),
      batteryPercent: optionalDouble(map['batteryPercent']),
      batteryCondition: optionalString(map['batteryCondition']),
      loraCommunicationStatus: optionalString(map['loraCommunicationStatus']),
      loraRssiDbm: optionalInt(map['loraRssiDbm']),
      esp32Status: optionalString(map['esp32Status']),
      dataOrigin: optionalString(map['dataOrigin']),
    );
  }
}

class CollarReading {
  const CollarReading({
    required this.id,
    required this.animalId,
    required this.name,
    required this.active,
    this.deviceIdentifier,
    this.lastSeenAt,
    this.latestTelemetry,
  });

  final int id;
  final int? animalId;
  final String? name;
  final String? deviceIdentifier;
  final bool active;
  final DateTime? lastSeenAt;
  final Telemetry? latestTelemetry;

  factory CollarReading.fromJson(Object? value) {
    final map = jsonMap(value, 'collar');
    final collar = jsonMap(map['collar'], 'collar details');
    return CollarReading(
      id: (collar['id'] as num).toInt(),
      animalId: optionalInt(collar['animalId']),
      name: optionalString(collar['name']),
      deviceIdentifier: optionalString(collar['deviceIdentifier']),
      active: collar['active'] as bool,
      lastSeenAt: optionalDate(collar['lastSeenAt']),
      latestTelemetry: map['latestTelemetry'] == null
          ? null
          : Telemetry.fromJson(map['latestTelemetry']),
    );
  }
}

class DashboardAlert {
  const DashboardAlert({
    required this.alertId,
    required this.state,
    required this.category,
    required this.severity,
    required this.createdAt,
    required this.historical,
    required this.source,
    required this.explanation,
    this.animalId,
    this.collarId,
    this.measuredAt,
  });

  final int alertId;
  final int? animalId;
  final int? collarId;
  final String state;
  final String category;
  final String severity;
  final DateTime? createdAt;
  final DateTime? measuredAt;
  final bool historical;
  final String source;
  final String explanation;

  factory DashboardAlert.fromJson(Object? value) {
    final map = jsonMap(value, 'dashboard alert');
    return DashboardAlert(
      alertId: (map['alertId'] as num).toInt(),
      animalId: optionalInt(map['animalId']),
      collarId: optionalInt(map['collarId']),
      state: map['state'] as String,
      category: map['category'] as String,
      severity: map['severity'] as String,
      createdAt: optionalDate(map['createdAt']),
      measuredAt: optionalDate(map['measuredAt']),
      historical: map['historical'] as bool,
      source: map['source'] as String,
      explanation: map['explanation'] as String,
    );
  }
}

class FarmDashboard {
  const FarmDashboard({
    required this.farm,
    required this.telemetryStaleAfterSeconds,
    required this.animals,
    required this.collars,
    required this.activeAlerts,
    required this.recentAlertHistory,
    required this.activeAlertsTruncated,
    required this.alertHistoryTruncated,
    this.generatedAt,
  });

  final Farm farm;
  final DateTime? generatedAt;
  final int telemetryStaleAfterSeconds;
  final List<Animal> animals;
  final List<CollarReading> collars;
  final List<DashboardAlert> activeAlerts;
  final List<DashboardAlert> recentAlertHistory;
  final bool activeAlertsTruncated;
  final bool alertHistoryTruncated;

  factory FarmDashboard.fromJson(Object? value) {
    final map = jsonMap(value, 'farm dashboard');
    return FarmDashboard(
      farm: Farm.fromJson(map['farm']),
      generatedAt: optionalDate(map['generatedAt']),
      telemetryStaleAfterSeconds:
          (map['telemetryStaleAfterSeconds'] as num).toInt(),
      animals: jsonList(
        map['animals'],
        'animals',
      ).map(Animal.fromJson).toList(growable: false),
      collars: jsonList(
        map['collars'],
        'collars',
      ).map(CollarReading.fromJson).toList(growable: false),
      activeAlerts: jsonList(
        map['activeAlerts'],
        'active alerts',
      ).map(DashboardAlert.fromJson).toList(growable: false),
      recentAlertHistory: jsonList(
        map['recentAlertHistory'],
        'alert history',
      ).map(DashboardAlert.fromJson).toList(growable: false),
      activeAlertsTruncated: map['activeAlertsTruncated'] as bool,
      alertHistoryTruncated: map['alertHistoryTruncated'] as bool,
    );
  }
}

class MlAssessment {
  const MlAssessment({
    required this.status,
    this.animalId,
    this.collarId,
    this.modelVersion,
    this.anomalyScore,
    this.riskCategory,
    this.explanation,
    this.dataOrigin,
    this.trainingDataOrigin,
    this.trainingDatasetVersion,
    this.trainingSampleCount,
    this.assessedAt,
  });

  final int? animalId;
  final int? collarId;
  final String status;
  final String? modelVersion;
  final double? anomalyScore;
  final String? riskCategory;
  final String? explanation;
  final String? dataOrigin;
  final String? trainingDataOrigin;
  final String? trainingDatasetVersion;
  final int? trainingSampleCount;
  final DateTime? assessedAt;

  factory MlAssessment.fromJson(Object? value) {
    final map = jsonMap(value, 'ML assessment');
    return MlAssessment(
      animalId: optionalInt(map['animalId']),
      collarId: optionalInt(map['collarId']),
      status: map['status'] as String,
      modelVersion: optionalString(map['modelVersion']),
      anomalyScore: optionalDouble(map['anomalyScore']),
      riskCategory: optionalString(map['riskCategory']),
      explanation: optionalString(map['explanation']),
      dataOrigin: optionalString(map['dataOrigin']),
      trainingDataOrigin: optionalString(map['trainingDataOrigin']),
      trainingDatasetVersion: optionalString(map['trainingDatasetVersion']),
      trainingSampleCount: optionalInt(map['trainingSampleCount']),
      assessedAt: optionalDate(map['assessedAt']),
    );
  }
}

class TelemetryPage {
  const TelemetryPage({
    required this.content,
    required this.totalPages,
    required this.totalElements,
  });

  final List<Telemetry> content;
  final int totalPages;
  final int totalElements;

  factory TelemetryPage.fromJson(Object? value) {
    final map = jsonMap(value, 'telemetry page');
    return TelemetryPage(
      content: jsonList(
        map['content'],
        'telemetry content',
      ).map(Telemetry.fromJson).toList(growable: false),
      totalPages: (map['totalPages'] as num).toInt(),
      totalElements: (map['totalElements'] as num).toInt(),
    );
  }
}

class AlertDetail {
  const AlertDetail({
    required this.alertId,
    required this.state,
    required this.supportingDetectionCount,
    this.createdAt,
    this.evidence,
  });

  final int alertId;
  final String state;
  final int supportingDetectionCount;
  final DateTime? createdAt;
  final JsonMap? evidence;

  factory AlertDetail.fromJson(Object? value) {
    final map = jsonMap(value, 'alert detail');
    return AlertDetail(
      alertId: (map['alertId'] as num).toInt(),
      state: map['state'] as String,
      supportingDetectionCount:
          (map['supportingDetectionCount'] as num).toInt(),
      createdAt: optionalDate(map['createdAt']),
      evidence:
          map['evidence'] == null ? null : jsonMap(map['evidence'], 'evidence'),
    );
  }
}

class SmartResponseNotification {
  const SmartResponseNotification({
    required this.channel,
    required this.status,
    required this.attemptCount,
    this.confirmedDeliveredAt,
    this.createdAt,
  });

  final String channel;
  final String status;
  final int attemptCount;
  final DateTime? confirmedDeliveredAt;
  final DateTime? createdAt;

  factory SmartResponseNotification.fromJson(Object? value) {
    final map = jsonMap(value, 'SmartResponse notification');
    return SmartResponseNotification(
      channel: map['channel'] as String,
      status: map['status'] as String,
      attemptCount: (map['attemptCount'] as num).toInt(),
      confirmedDeliveredAt: optionalDate(map['confirmedDeliveredAt']),
      createdAt: optionalDate(map['createdAt']),
    );
  }
}
