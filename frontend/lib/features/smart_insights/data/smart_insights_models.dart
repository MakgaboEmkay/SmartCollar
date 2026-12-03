class SmartInsightsResponse {
  const SmartInsightsResponse({
    required this.farmId,
    required this.farmName,
    required this.from,
    required this.to,
    required this.comparisonFrom,
    required this.comparisonTo,
    required this.requestedDataOrigin,
    required this.generatedAt,
    required this.totalAnimals,
    required this.animalDistribution,
    required this.collarCoverage,
    required this.telemetry,
    required this.telemetryTrend,
    required this.detections,
    required this.alerts,
    required this.mlAssessments,
    required this.mlScoreTrend,
    required this.smartCare,
    required this.smartResponse,
    required this.smartResponseIncidents,
    required this.comparison,
    required this.limitations,
  });

  final int farmId;
  final String farmName;
  final DateTime from;
  final DateTime to;
  final DateTime comparisonFrom;
  final DateTime comparisonTo;
  final String requestedDataOrigin;
  final DateTime generatedAt;
  final int totalAnimals;
  final List<SmartInsightsSpeciesCount> animalDistribution;
  final List<SmartInsightsCollarCoverage> collarCoverage;
  final List<SmartInsightsTelemetrySummary> telemetry;
  final List<SmartInsightsTelemetryTrend> telemetryTrend;
  final List<SmartInsightsDetectionSummary> detections;
  final List<SmartInsightsAlertSummary> alerts;
  final List<SmartInsightsMlSummary> mlAssessments;
  final List<SmartInsightsMlScoreTrend> mlScoreTrend;
  final SmartInsightsCareSummary smartCare;
  final List<SmartInsightsNotificationSummary> smartResponse;
  final List<SmartInsightsIncidentSummary> smartResponseIncidents;
  final List<SmartInsightsPeriodComparison> comparison;
  final List<String> limitations;

  factory SmartInsightsResponse.fromJson(Map<String, dynamic> json) {
    return SmartInsightsResponse(
      farmId: _requiredInt(json, 'farmId'),
      farmName: _requiredString(json, 'farmName'),
      from: _requiredDateOnly(json, 'from'),
      to: _requiredDateOnly(json, 'to'),
      comparisonFrom: _requiredDateOnly(json, 'comparisonFrom'),
      comparisonTo: _requiredDateOnly(json, 'comparisonTo'),
      requestedDataOrigin: _requiredString(json, 'requestedDataOrigin'),
      generatedAt: _requiredDateTime(json, 'generatedAt'),
      totalAnimals: _requiredInt(json, 'totalAnimals'),
      animalDistribution: _requiredList(
        json,
        'animalDistribution',
        SmartInsightsSpeciesCount.fromJson,
      ),
      collarCoverage: _requiredList(
        json,
        'collarCoverage',
        SmartInsightsCollarCoverage.fromJson,
      ),
      telemetry: _requiredList(
        json,
        'telemetry',
        SmartInsightsTelemetrySummary.fromJson,
      ),
      telemetryTrend: _requiredList(
        json,
        'telemetryTrend',
        SmartInsightsTelemetryTrend.fromJson,
      ),
      detections: _requiredList(
        json,
        'detections',
        SmartInsightsDetectionSummary.fromJson,
      ),
      alerts: _requiredList(json, 'alerts', SmartInsightsAlertSummary.fromJson),
      mlAssessments: _requiredList(
        json,
        'mlAssessments',
        SmartInsightsMlSummary.fromJson,
      ),
      mlScoreTrend: _requiredList(
        json,
        'mlScoreTrend',
        SmartInsightsMlScoreTrend.fromJson,
      ),
      smartCare: SmartInsightsCareSummary.fromJson(
        _requiredMap(json, 'smartCare'),
      ),
      smartResponse: _requiredList(
        json,
        'smartResponse',
        SmartInsightsNotificationSummary.fromJson,
      ),
      smartResponseIncidents: _requiredList(
        json,
        'smartResponseIncidents',
        SmartInsightsIncidentSummary.fromJson,
      ),
      comparison: _requiredList(
        json,
        'comparison',
        SmartInsightsPeriodComparison.fromJson,
      ),
      limitations: _requiredStrings(json, 'limitations'),
    );
  }
}

class SmartInsightsSpeciesCount {
  const SmartInsightsSpeciesCount({
    required this.species,
    required this.animalCount,
  });

  final String species;
  final int animalCount;

  factory SmartInsightsSpeciesCount.fromJson(Map<String, dynamic> json) =>
      SmartInsightsSpeciesCount(
        species: _requiredString(json, 'species'),
        animalCount: _requiredInt(json, 'animalCount'),
      );
}

class SmartInsightsCollarCoverage {
  const SmartInsightsCollarCoverage({
    required this.dataOrigin,
    required this.totalCollars,
    required this.activeCollars,
    required this.assignedCollars,
    required this.freshCollars,
    required this.collarsWithoutReadings,
    required this.lowOrCriticalBatteryCollars,
    required this.averageLatestBatteryPercent,
  });

  final String dataOrigin;
  final int totalCollars;
  final int activeCollars;
  final int assignedCollars;
  final int freshCollars;
  final int collarsWithoutReadings;
  final int lowOrCriticalBatteryCollars;
  final double? averageLatestBatteryPercent;

  factory SmartInsightsCollarCoverage.fromJson(Map<String, dynamic> json) =>
      SmartInsightsCollarCoverage(
        dataOrigin: _requiredString(json, 'dataOrigin'),
        totalCollars: _requiredInt(json, 'totalCollars'),
        activeCollars: _requiredInt(json, 'activeCollars'),
        assignedCollars: _requiredInt(json, 'assignedCollars'),
        freshCollars: _requiredInt(json, 'freshCollars'),
        collarsWithoutReadings: _requiredInt(json, 'collarsWithoutReadings'),
        lowOrCriticalBatteryCollars: _requiredInt(
          json,
          'lowOrCriticalBatteryCollars',
        ),
        averageLatestBatteryPercent: _optionalDouble(
          json,
          'averageLatestBatteryPercent',
        ),
      );
}

class SmartInsightsTelemetrySummary {
  const SmartInsightsTelemetrySummary({
    required this.dataOrigin,
    required this.readingCount,
    required this.animalsWithReadings,
    required this.animalsWithoutReadings,
    required this.activityValueCount,
    required this.averageActivityPercent,
    required this.temperatureValueCount,
    required this.averageTemperatureC,
    required this.batteryValueCount,
    required this.averageBatteryPercent,
    required this.latestMeasuredAt,
    required this.latestReceivedAt,
  });

  final String dataOrigin;
  final int readingCount;
  final int animalsWithReadings;
  final int animalsWithoutReadings;
  final int activityValueCount;
  final double? averageActivityPercent;
  final int temperatureValueCount;
  final double? averageTemperatureC;
  final int batteryValueCount;
  final double? averageBatteryPercent;
  final DateTime? latestMeasuredAt;
  final DateTime? latestReceivedAt;

  factory SmartInsightsTelemetrySummary.fromJson(Map<String, dynamic> json) =>
      SmartInsightsTelemetrySummary(
        dataOrigin: _requiredString(json, 'dataOrigin'),
        readingCount: _requiredInt(json, 'readingCount'),
        animalsWithReadings: _requiredInt(json, 'animalsWithReadings'),
        animalsWithoutReadings: _requiredInt(json, 'animalsWithoutReadings'),
        activityValueCount: _requiredInt(json, 'activityValueCount'),
        averageActivityPercent: _optionalDouble(json, 'averageActivityPercent'),
        temperatureValueCount: _requiredInt(json, 'temperatureValueCount'),
        averageTemperatureC: _optionalDouble(json, 'averageTemperatureC'),
        batteryValueCount: _requiredInt(json, 'batteryValueCount'),
        averageBatteryPercent: _optionalDouble(json, 'averageBatteryPercent'),
        latestMeasuredAt: _optionalDateTime(json, 'latestMeasuredAt'),
        latestReceivedAt: _optionalDateTime(json, 'latestReceivedAt'),
      );
}

class SmartInsightsTelemetryTrend {
  const SmartInsightsTelemetryTrend({
    required this.date,
    required this.dataOrigin,
    required this.readingCount,
    required this.animalsWithReadings,
    required this.activityValueCount,
    required this.averageActivityPercent,
    required this.temperatureValueCount,
    required this.averageTemperatureC,
    required this.batteryValueCount,
    required this.averageBatteryPercent,
  });

  final DateTime date;
  final String dataOrigin;
  final int readingCount;
  final int animalsWithReadings;
  final int activityValueCount;
  final double? averageActivityPercent;
  final int temperatureValueCount;
  final double? averageTemperatureC;
  final int batteryValueCount;
  final double? averageBatteryPercent;

  factory SmartInsightsTelemetryTrend.fromJson(Map<String, dynamic> json) =>
      SmartInsightsTelemetryTrend(
        date: _requiredDateOnly(json, 'date'),
        dataOrigin: _requiredString(json, 'dataOrigin'),
        readingCount: _requiredInt(json, 'readingCount'),
        animalsWithReadings: _requiredInt(json, 'animalsWithReadings'),
        activityValueCount: _requiredInt(json, 'activityValueCount'),
        averageActivityPercent: _optionalDouble(json, 'averageActivityPercent'),
        temperatureValueCount: _requiredInt(json, 'temperatureValueCount'),
        averageTemperatureC: _optionalDouble(json, 'averageTemperatureC'),
        batteryValueCount: _requiredInt(json, 'batteryValueCount'),
        averageBatteryPercent: _optionalDouble(json, 'averageBatteryPercent'),
      );
}

class SmartInsightsDetectionSummary {
  const SmartInsightsDetectionSummary({
    required this.dataOrigin,
    required this.severity,
    required this.category,
    required this.detectionCount,
  });

  final String dataOrigin;
  final String severity;
  final String category;
  final int detectionCount;

  factory SmartInsightsDetectionSummary.fromJson(Map<String, dynamic> json) =>
      SmartInsightsDetectionSummary(
        dataOrigin: _requiredString(json, 'dataOrigin'),
        severity: _requiredString(json, 'severity'),
        category: _requiredString(json, 'category'),
        detectionCount: _requiredInt(json, 'detectionCount'),
      );
}

class SmartInsightsAlertSummary {
  const SmartInsightsAlertSummary({
    required this.dataOrigin,
    required this.state,
    required this.severity,
    required this.alertCount,
  });

  final String dataOrigin;
  final String state;
  final String severity;
  final int alertCount;

  factory SmartInsightsAlertSummary.fromJson(Map<String, dynamic> json) =>
      SmartInsightsAlertSummary(
        dataOrigin: _requiredString(json, 'dataOrigin'),
        state: _requiredString(json, 'state'),
        severity: _requiredString(json, 'severity'),
        alertCount: _requiredInt(json, 'alertCount'),
      );
}

class SmartInsightsMlSummary {
  const SmartInsightsMlSummary({
    required this.dataOrigin,
    required this.status,
    required this.assessmentCount,
    required this.scoredAssessmentCount,
    required this.averageAnomalyScore,
  });

  final String dataOrigin;
  final String status;
  final int assessmentCount;
  final int scoredAssessmentCount;
  final double? averageAnomalyScore;

  factory SmartInsightsMlSummary.fromJson(Map<String, dynamic> json) =>
      SmartInsightsMlSummary(
        dataOrigin: _requiredString(json, 'dataOrigin'),
        status: _requiredString(json, 'status'),
        assessmentCount: _requiredInt(json, 'assessmentCount'),
        scoredAssessmentCount: _requiredInt(json, 'scoredAssessmentCount'),
        averageAnomalyScore: _optionalDouble(json, 'averageAnomalyScore'),
      );
}

class SmartInsightsMlScoreTrend {
  const SmartInsightsMlScoreTrend({
    required this.date,
    required this.dataOrigin,
    required this.scoredAssessmentCount,
    required this.averageAnomalyScore,
  });

  final DateTime date;
  final String dataOrigin;
  final int scoredAssessmentCount;
  final double? averageAnomalyScore;

  factory SmartInsightsMlScoreTrend.fromJson(Map<String, dynamic> json) =>
      SmartInsightsMlScoreTrend(
        date: _requiredDateOnly(json, 'date'),
        dataOrigin: _requiredString(json, 'dataOrigin'),
        scoredAssessmentCount: _requiredInt(json, 'scoredAssessmentCount'),
        averageAnomalyScore: _optionalDouble(json, 'averageAnomalyScore'),
      );
}

class SmartInsightsCareSummary {
  const SmartInsightsCareSummary({
    required this.healthProfileCount,
    required this.profileStatuses,
    required this.healthRecords,
    required this.vaccinationRecordCount,
    required this.animalsWithVaccinationRecords,
    required this.overdueVaccinationsAsOfPeriodEnd,
    required this.vaccinationsDueWithin30DaysAfterPeriodEnd,
    required this.treatmentRecordCount,
    required this.activeTreatmentsAsOfPeriodEnd,
    required this.veterinaryVisitCount,
    required this.pendingReminders,
    required this.overdueRemindersAsOfPeriodEnd,
    required this.completedReminders,
    required this.cancelledReminders,
  });

  final int healthProfileCount;
  final List<SmartInsightsProfileStatus> profileStatuses;
  final List<SmartInsightsHealthRecordCount> healthRecords;
  final int vaccinationRecordCount;
  final int animalsWithVaccinationRecords;
  final int overdueVaccinationsAsOfPeriodEnd;
  final int vaccinationsDueWithin30DaysAfterPeriodEnd;
  final int treatmentRecordCount;
  final int activeTreatmentsAsOfPeriodEnd;
  final int veterinaryVisitCount;
  final int pendingReminders;
  final int overdueRemindersAsOfPeriodEnd;
  final int completedReminders;
  final int cancelledReminders;

  factory SmartInsightsCareSummary.fromJson(Map<String, dynamic> json) =>
      SmartInsightsCareSummary(
        healthProfileCount: _requiredInt(json, 'healthProfileCount'),
        profileStatuses: _requiredList(
          json,
          'profileStatuses',
          SmartInsightsProfileStatus.fromJson,
        ),
        healthRecords: _requiredList(
          json,
          'healthRecords',
          SmartInsightsHealthRecordCount.fromJson,
        ),
        vaccinationRecordCount: _requiredInt(json, 'vaccinationRecordCount'),
        animalsWithVaccinationRecords: _requiredInt(
          json,
          'animalsWithVaccinationRecords',
        ),
        overdueVaccinationsAsOfPeriodEnd: _requiredInt(
          json,
          'overdueVaccinationsAsOfPeriodEnd',
        ),
        vaccinationsDueWithin30DaysAfterPeriodEnd: _requiredInt(
          json,
          'vaccinationsDueWithin30DaysAfterPeriodEnd',
        ),
        treatmentRecordCount: _requiredInt(json, 'treatmentRecordCount'),
        activeTreatmentsAsOfPeriodEnd: _requiredInt(
          json,
          'activeTreatmentsAsOfPeriodEnd',
        ),
        veterinaryVisitCount: _requiredInt(json, 'veterinaryVisitCount'),
        pendingReminders: _requiredInt(json, 'pendingReminders'),
        overdueRemindersAsOfPeriodEnd: _requiredInt(
          json,
          'overdueRemindersAsOfPeriodEnd',
        ),
        completedReminders: _requiredInt(json, 'completedReminders'),
        cancelledReminders: _requiredInt(json, 'cancelledReminders'),
      );
}

class SmartInsightsProfileStatus {
  const SmartInsightsProfileStatus({
    required this.status,
    required this.animalCount,
  });

  final String status;
  final int animalCount;

  factory SmartInsightsProfileStatus.fromJson(Map<String, dynamic> json) =>
      SmartInsightsProfileStatus(
        status: _requiredString(json, 'status'),
        animalCount: _requiredInt(json, 'animalCount'),
      );
}

class SmartInsightsHealthRecordCount {
  const SmartInsightsHealthRecordCount({
    required this.recordType,
    required this.recordCount,
  });

  final String recordType;
  final int recordCount;

  factory SmartInsightsHealthRecordCount.fromJson(Map<String, dynamic> json) =>
      SmartInsightsHealthRecordCount(
        recordType: _requiredString(json, 'recordType'),
        recordCount: _requiredInt(json, 'recordCount'),
      );
}

class SmartInsightsNotificationSummary {
  const SmartInsightsNotificationSummary({
    required this.dataOrigin,
    required this.channel,
    required this.status,
    required this.notificationCount,
  });

  final String dataOrigin;
  final String channel;
  final String status;
  final int notificationCount;

  factory SmartInsightsNotificationSummary.fromJson(
    Map<String, dynamic> json,
  ) => SmartInsightsNotificationSummary(
    dataOrigin: _requiredString(json, 'dataOrigin'),
    channel: _requiredString(json, 'channel'),
    status: _requiredString(json, 'status'),
    notificationCount: _requiredInt(json, 'notificationCount'),
  );
}

class SmartInsightsIncidentSummary {
  const SmartInsightsIncidentSummary({
    required this.dataOrigin,
    required this.state,
    required this.severity,
    required this.incidentCount,
  });

  final String dataOrigin;
  final String state;
  final String severity;
  final int incidentCount;

  factory SmartInsightsIncidentSummary.fromJson(Map<String, dynamic> json) =>
      SmartInsightsIncidentSummary(
        dataOrigin: _requiredString(json, 'dataOrigin'),
        state: _requiredString(json, 'state'),
        severity: _requiredString(json, 'severity'),
        incidentCount: _requiredInt(json, 'incidentCount'),
      );
}

class SmartInsightsPeriodComparison {
  const SmartInsightsPeriodComparison({
    required this.dataOrigin,
    required this.currentTelemetryReadings,
    required this.previousTelemetryReadings,
    required this.currentDetections,
    required this.previousDetections,
    required this.currentAlerts,
    required this.previousAlerts,
    required this.currentMlAssessments,
    required this.previousMlAssessments,
  });

  final String dataOrigin;
  final int currentTelemetryReadings;
  final int previousTelemetryReadings;
  final int currentDetections;
  final int previousDetections;
  final int currentAlerts;
  final int previousAlerts;
  final int currentMlAssessments;
  final int previousMlAssessments;

  factory SmartInsightsPeriodComparison.fromJson(
    Map<String, dynamic> json,
  ) => SmartInsightsPeriodComparison(
    dataOrigin: _requiredString(json, 'dataOrigin'),
    currentTelemetryReadings: _requiredInt(json, 'currentTelemetryReadings'),
    previousTelemetryReadings: _requiredInt(json, 'previousTelemetryReadings'),
    currentDetections: _requiredInt(json, 'currentDetections'),
    previousDetections: _requiredInt(json, 'previousDetections'),
    currentAlerts: _requiredInt(json, 'currentAlerts'),
    previousAlerts: _requiredInt(json, 'previousAlerts'),
    currentMlAssessments: _requiredInt(json, 'currentMlAssessments'),
    previousMlAssessments: _requiredInt(json, 'previousMlAssessments'),
  );
}

List<T> _requiredList<T>(
  Map<String, dynamic> json,
  String key,
  T Function(Map<String, dynamic>) parse,
) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return value
      .map((item) => parse(_mapValue(item, key)))
      .toList(growable: false);
}

List<String> _requiredStrings(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List || value.any((item) => item is! String)) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return value.cast<String>().toList(growable: false);
}

Map<String, dynamic> _requiredMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! Map<String, dynamic>) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return value;
}

Map<String, dynamic> _mapValue(Object? value, String key) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Invalid item in $key in SmartInsights response');
  }
  return value;
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return value;
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return value.toInt();
}

double? _optionalDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! num || !value.isFinite) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return value.toDouble();
}

DateTime _requiredDateOnly(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  if (parsed == null || _dateOnlyToJson(parsed) != value) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return parsed;
}

DateTime _requiredDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  final parsed = value is String ? DateTime.tryParse(value) : null;
  if (parsed == null) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return parsed.toUtc();
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  final parsed = value is String ? DateTime.tryParse(value) : null;
  if (parsed == null) {
    throw FormatException('Invalid $key in SmartInsights response');
  }
  return parsed.toUtc();
}

String _dateOnlyToJson(DateTime value) {
  final date = value.toUtc();
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
