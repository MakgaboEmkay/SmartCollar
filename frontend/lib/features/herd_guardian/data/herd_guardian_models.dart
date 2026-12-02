import '../../monitoring/data/monitoring_models.dart';

typedef HerdGuardianPageResponse<T> = MonitoringPageResponse<T>;

class AnimalBaselineMetricResponse {
  const AnimalBaselineMetricResponse({
    required this.metric,
    required this.unit,
    required this.utcHour,
    required this.categoryValue,
    required this.sampleCount,
    required this.occurrenceCount,
    required this.status,
    required this.confidence,
    required this.confidenceBasis,
    required this.median,
    required this.medianAbsoluteDeviation,
    required this.expectedLowerBound,
    required this.expectedUpperBound,
    required this.centerLatitude,
    required this.centerLongitude,
  });

  final String metric;
  final String unit;
  final int? utcHour;
  final String? categoryValue;
  final int sampleCount;
  final int occurrenceCount;
  final String status;
  final String confidence;
  final String confidenceBasis;
  final double? median;
  final double? medianAbsoluteDeviation;
  final double? expectedLowerBound;
  final double? expectedUpperBound;
  final double? centerLatitude;
  final double? centerLongitude;

  factory AnimalBaselineMetricResponse.fromJson(Map<String, dynamic> json) =>
      AnimalBaselineMetricResponse(
        metric: _requiredString(json, 'metric'),
        unit: _requiredString(json, 'unit'),
        utcHour: _optionalInt(json, 'utcHour'),
        categoryValue: _optionalString(json, 'categoryValue'),
        sampleCount: _requiredInt(json, 'sampleCount'),
        occurrenceCount: _requiredInt(json, 'occurrenceCount'),
        status: _requiredString(json, 'status'),
        confidence: _requiredString(json, 'confidence'),
        confidenceBasis: _requiredString(json, 'confidenceBasis'),
        median: _optionalDouble(json, 'median'),
        medianAbsoluteDeviation: _optionalDouble(
          json,
          'medianAbsoluteDeviation',
        ),
        expectedLowerBound: _optionalDouble(json, 'expectedLowerBound'),
        expectedUpperBound: _optionalDouble(json, 'expectedUpperBound'),
        centerLatitude: _optionalDouble(json, 'centerLatitude'),
        centerLongitude: _optionalDouble(json, 'centerLongitude'),
      );

  Map<String, Object?> toJson() => {
    'metric': metric,
    'unit': unit,
    'utcHour': utcHour,
    'categoryValue': categoryValue,
    'sampleCount': sampleCount,
    'occurrenceCount': occurrenceCount,
    'status': status,
    'confidence': confidence,
    'confidenceBasis': confidenceBasis,
    'median': median,
    'medianAbsoluteDeviation': medianAbsoluteDeviation,
    'expectedLowerBound': expectedLowerBound,
    'expectedUpperBound': expectedUpperBound,
    'centerLatitude': centerLatitude,
    'centerLongitude': centerLongitude,
  };
}

class AnimalBaselineResponse {
  const AnimalBaselineResponse({
    required this.farmId,
    required this.animalId,
    required this.algorithmVersion,
    required this.status,
    required this.windowStart,
    required this.windowEnd,
    required this.latestMeasurementAt,
    required this.createdAt,
    required this.updatedAt,
    required this.metrics,
  });

  final int farmId;
  final int animalId;
  final String algorithmVersion;
  final String status;
  final DateTime windowStart;
  final DateTime windowEnd;
  final DateTime? latestMeasurementAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<AnimalBaselineMetricResponse> metrics;

  factory AnimalBaselineResponse.fromJson(Map<String, dynamic> json) {
    final rawMetrics = json['metrics'];
    if (rawMetrics is! List) {
      throw const FormatException('Invalid metrics in baseline response');
    }
    return AnimalBaselineResponse(
      farmId: _requiredInt(json, 'farmId'),
      animalId: _requiredInt(json, 'animalId'),
      algorithmVersion: _requiredString(json, 'algorithmVersion'),
      status: _requiredString(json, 'status'),
      windowStart: _requiredDateTime(json, 'windowStart'),
      windowEnd: _requiredDateTime(json, 'windowEnd'),
      latestMeasurementAt: _optionalDateTime(json, 'latestMeasurementAt'),
      createdAt: _requiredDateTime(json, 'createdAt'),
      updatedAt: _requiredDateTime(json, 'updatedAt'),
      metrics: rawMetrics
          .map((metric) {
            if (metric is! Map<String, dynamic>) {
              throw const FormatException('Invalid baseline metric');
            }
            return AnimalBaselineMetricResponse.fromJson(metric);
          })
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => {
    'farmId': farmId,
    'animalId': animalId,
    'algorithmVersion': algorithmVersion,
    'status': status,
    'windowStart': _dateTimeToJson(windowStart),
    'windowEnd': _dateTimeToJson(windowEnd),
    'latestMeasurementAt': _optionalDateTimeToJson(latestMeasurementAt),
    'createdAt': _dateTimeToJson(createdAt),
    'updatedAt': _dateTimeToJson(updatedAt),
    'metrics': metrics.map((metric) => metric.toJson()).toList(growable: false),
  };
}

class HerdGuardianMlFeatureDeviation {
  const HerdGuardianMlFeatureDeviation({
    required this.feature,
    required this.unit,
    required this.observedValue,
    required this.trainingMedian,
    required this.differenceFromMedian,
    required this.robustZScore,
    required this.missing,
    required this.trainingMissingRate,
    required this.trainingFrequency,
    required this.unseenCategory,
  });

  final String feature;
  final String unit;
  final Object? observedValue;
  final double? trainingMedian;
  final double? differenceFromMedian;
  final double? robustZScore;
  final bool? missing;
  final double? trainingMissingRate;
  final double? trainingFrequency;
  final bool? unseenCategory;

  factory HerdGuardianMlFeatureDeviation.fromJson(Map<String, dynamic> json) =>
      HerdGuardianMlFeatureDeviation(
        feature: _requiredString(json, 'feature'),
        unit: _requiredString(json, 'unit'),
        observedValue: _optionalScalar(json, 'observedValue'),
        trainingMedian: _optionalDouble(json, 'trainingMedian'),
        differenceFromMedian: _optionalDouble(json, 'differenceFromMedian'),
        robustZScore: _optionalDouble(json, 'robustZScore'),
        missing: _optionalBool(json, 'missing'),
        trainingMissingRate: _optionalDouble(json, 'trainingMissingRate'),
        trainingFrequency: _optionalDouble(json, 'trainingFrequency'),
        unseenCategory: _optionalBool(json, 'unseenCategory'),
      );

  Map<String, Object?> toJson() => {
    'feature': feature,
    'unit': unit,
    'observedValue': observedValue,
    'trainingMedian': trainingMedian,
    'differenceFromMedian': differenceFromMedian,
    'robustZScore': robustZScore,
    'missing': missing,
    'trainingMissingRate': trainingMissingRate,
    'trainingFrequency': trainingFrequency,
    'unseenCategory': unseenCategory,
  };
}

class HerdGuardianMlAssessmentResponse {
  const HerdGuardianMlAssessmentResponse({
    required this.assessmentId,
    required this.readingId,
    required this.eventUuid,
    required this.farmId,
    required this.animalId,
    required this.collarId,
    required this.assignmentId,
    required this.status,
    required this.failureCode,
    required this.modelVersion,
    required this.anomalyScore,
    required this.riskCategory,
    required this.featureDeviations,
    required this.explanation,
    required this.dataOrigin,
    required this.trainingDataOrigin,
    required this.trainingDatasetVersion,
    required this.trainingSampleCount,
    required this.calibratedProbability,
    required this.modelTrainedAt,
    required this.trainingPeriodStart,
    required this.trainingPeriodEnd,
    required this.measuredAt,
    required this.receivedAt,
    required this.assessedAt,
  });

  final int assessmentId;
  final int readingId;
  final String eventUuid;
  final int farmId;
  final int animalId;
  final int? collarId;
  final int? assignmentId;
  final String status;
  final String? failureCode;
  final String? modelVersion;
  final double? anomalyScore;
  final String? riskCategory;
  final List<HerdGuardianMlFeatureDeviation> featureDeviations;
  final String explanation;
  final String dataOrigin;
  final String? trainingDataOrigin;
  final String? trainingDatasetVersion;
  final int? trainingSampleCount;
  final bool? calibratedProbability;
  final DateTime? modelTrainedAt;
  final DateTime? trainingPeriodStart;
  final DateTime? trainingPeriodEnd;
  final DateTime measuredAt;
  final DateTime? receivedAt;
  final DateTime assessedAt;

  factory HerdGuardianMlAssessmentResponse.fromJson(Map<String, dynamic> json) {
    final rawDeviations = json['featureDeviations'];
    if (rawDeviations is! List) {
      throw const FormatException('Invalid featureDeviations in ML assessment');
    }
    return HerdGuardianMlAssessmentResponse(
      assessmentId: _requiredInt(json, 'assessmentId'),
      readingId: _requiredInt(json, 'readingId'),
      eventUuid: _requiredString(json, 'eventUuid'),
      farmId: _requiredInt(json, 'farmId'),
      animalId: _requiredInt(json, 'animalId'),
      collarId: _optionalInt(json, 'collarId'),
      assignmentId: _optionalInt(json, 'assignmentId'),
      status: _requiredString(json, 'status'),
      failureCode: _optionalString(json, 'failureCode'),
      modelVersion: _optionalString(json, 'modelVersion'),
      anomalyScore: _optionalDouble(json, 'anomalyScore'),
      riskCategory: _optionalString(json, 'riskCategory'),
      featureDeviations: rawDeviations
          .map((deviation) {
            if (deviation is! Map<String, dynamic>) {
              throw const FormatException('Invalid ML feature deviation');
            }
            return HerdGuardianMlFeatureDeviation.fromJson(deviation);
          })
          .toList(growable: false),
      explanation: _requiredString(json, 'explanation'),
      dataOrigin: _requiredString(json, 'dataOrigin'),
      trainingDataOrigin: _optionalString(json, 'trainingDataOrigin'),
      trainingDatasetVersion: _optionalString(json, 'trainingDatasetVersion'),
      trainingSampleCount: _optionalInt(json, 'trainingSampleCount'),
      calibratedProbability: _optionalBool(json, 'calibratedProbability'),
      modelTrainedAt: _optionalDateTime(json, 'modelTrainedAt'),
      trainingPeriodStart: _optionalDateTime(json, 'trainingPeriodStart'),
      trainingPeriodEnd: _optionalDateTime(json, 'trainingPeriodEnd'),
      measuredAt: _requiredDateTime(json, 'measuredAt'),
      receivedAt: _optionalDateTime(json, 'receivedAt'),
      assessedAt: _requiredDateTime(json, 'assessedAt'),
    );
  }

  Map<String, Object?> toJson() => {
    'assessmentId': assessmentId,
    'readingId': readingId,
    'eventUuid': eventUuid,
    'farmId': farmId,
    'animalId': animalId,
    'collarId': collarId,
    'assignmentId': assignmentId,
    'status': status,
    'failureCode': failureCode,
    'modelVersion': modelVersion,
    'anomalyScore': anomalyScore,
    'riskCategory': riskCategory,
    'featureDeviations': featureDeviations
        .map((deviation) => deviation.toJson())
        .toList(growable: false),
    'explanation': explanation,
    'dataOrigin': dataOrigin,
    'trainingDataOrigin': trainingDataOrigin,
    'trainingDatasetVersion': trainingDatasetVersion,
    'trainingSampleCount': trainingSampleCount,
    'calibratedProbability': calibratedProbability,
    'modelTrainedAt': _optionalDateTimeToJson(modelTrainedAt),
    'trainingPeriodStart': _optionalDateTimeToJson(trainingPeriodStart),
    'trainingPeriodEnd': _optionalDateTimeToJson(trainingPeriodEnd),
    'measuredAt': _dateTimeToJson(measuredAt),
    'receivedAt': _optionalDateTimeToJson(receivedAt),
    'assessedAt': _dateTimeToJson(assessedAt),
  };
}

class HerdGuardianDetectionResponse {
  const HerdGuardianDetectionResponse({
    required this.detectionId,
    required this.readingId,
    required this.eventUuid,
    required this.farmId,
    required this.animalId,
    required this.collarId,
    required this.category,
    required this.observedValue,
    required this.unit,
    required this.expectedMedian,
    required this.expectedLowerBound,
    required this.expectedUpperBound,
    required this.deviationMagnitude,
    required this.severity,
    required this.confidence,
    required this.supportingSampleCount,
    required this.measuredAt,
    required this.detectedAt,
    required this.historical,
    required this.explanation,
    required this.source,
    required this.mlAssessment,
  });

  final int detectionId;
  final int readingId;
  final String eventUuid;
  final int farmId;
  final int animalId;
  final int? collarId;
  final String category;
  final String observedValue;
  final String unit;
  final double? expectedMedian;
  final double? expectedLowerBound;
  final double? expectedUpperBound;
  final double? deviationMagnitude;
  final String severity;
  final String confidence;
  final int supportingSampleCount;
  final DateTime measuredAt;
  final DateTime detectedAt;
  final bool historical;
  final String explanation;
  final String source;
  final HerdGuardianMlAssessmentResponse? mlAssessment;

  factory HerdGuardianDetectionResponse.fromJson(Map<String, dynamic> json) {
    final historical = json['historical'];
    if (historical is! bool) {
      throw const FormatException('Invalid historical in detection response');
    }
    final rawAssessment = json['mlAssessment'];
    if (rawAssessment != null && rawAssessment is! Map<String, dynamic>) {
      throw const FormatException('Invalid mlAssessment in detection response');
    }
    return HerdGuardianDetectionResponse(
      detectionId: _requiredInt(json, 'detectionId'),
      readingId: _requiredInt(json, 'readingId'),
      eventUuid: _requiredString(json, 'eventUuid'),
      farmId: _requiredInt(json, 'farmId'),
      animalId: _requiredInt(json, 'animalId'),
      collarId: _optionalInt(json, 'collarId'),
      category: _requiredString(json, 'category'),
      observedValue: _requiredString(json, 'observedValue'),
      unit: _requiredString(json, 'unit'),
      expectedMedian: _optionalDouble(json, 'expectedMedian'),
      expectedLowerBound: _optionalDouble(json, 'expectedLowerBound'),
      expectedUpperBound: _optionalDouble(json, 'expectedUpperBound'),
      deviationMagnitude: _optionalDouble(json, 'deviationMagnitude'),
      severity: _requiredString(json, 'severity'),
      confidence: _requiredString(json, 'confidence'),
      supportingSampleCount: _requiredInt(json, 'supportingSampleCount'),
      measuredAt: _requiredDateTime(json, 'measuredAt'),
      detectedAt: _requiredDateTime(json, 'detectedAt'),
      historical: historical,
      explanation: _requiredString(json, 'explanation'),
      source: _requiredString(json, 'source'),
      mlAssessment: rawAssessment == null
          ? null
          : HerdGuardianMlAssessmentResponse.fromJson(rawAssessment),
    );
  }

  Map<String, Object?> toJson() => {
    'detectionId': detectionId,
    'readingId': readingId,
    'eventUuid': eventUuid,
    'farmId': farmId,
    'animalId': animalId,
    'collarId': collarId,
    'category': category,
    'observedValue': observedValue,
    'unit': unit,
    'expectedMedian': expectedMedian,
    'expectedLowerBound': expectedLowerBound,
    'expectedUpperBound': expectedUpperBound,
    'deviationMagnitude': deviationMagnitude,
    'severity': severity,
    'confidence': confidence,
    'supportingSampleCount': supportingSampleCount,
    'measuredAt': _dateTimeToJson(measuredAt),
    'detectedAt': _dateTimeToJson(detectedAt),
    'historical': historical,
    'explanation': explanation,
    'source': source,
    'mlAssessment': mlAssessment?.toJson(),
  };
}

class HerdGuardianAlertResponseItem {
  const HerdGuardianAlertResponseItem({
    required this.responseId,
    required this.userId,
    required this.action,
    required this.note,
    required this.createdAt,
  });

  final int responseId;
  final int userId;
  final String action;
  final String? note;
  final DateTime createdAt;

  factory HerdGuardianAlertResponseItem.fromJson(Map<String, dynamic> json) =>
      HerdGuardianAlertResponseItem(
        responseId: _requiredInt(json, 'responseId'),
        userId: _requiredInt(json, 'userId'),
        action: _requiredString(json, 'action'),
        note: _optionalString(json, 'note'),
        createdAt: _requiredDateTime(json, 'createdAt'),
      );

  Map<String, Object?> toJson() => {
    'responseId': responseId,
    'userId': userId,
    'action': action,
    'note': note,
    'createdAt': _dateTimeToJson(createdAt),
  };
}

class HerdGuardianAlertResponse {
  const HerdGuardianAlertResponse({
    required this.alertId,
    required this.farmId,
    required this.animalId,
    required this.collarId,
    required this.state,
    required this.createdAt,
    required this.acknowledgedAt,
    required this.resolvedAt,
    required this.evidence,
    required this.supportingDetectionCount,
    required this.responses,
  });

  final int alertId;
  final int farmId;
  final int animalId;
  final int? collarId;
  final String state;
  final DateTime createdAt;
  final DateTime? acknowledgedAt;
  final DateTime? resolvedAt;
  final HerdGuardianDetectionResponse evidence;
  final int supportingDetectionCount;
  final List<HerdGuardianAlertResponseItem> responses;

  factory HerdGuardianAlertResponse.fromJson(Map<String, dynamic> json) {
    final evidence = json['evidence'];
    final rawResponses = json['responses'];
    if (evidence is! Map<String, dynamic> || rawResponses is! List) {
      throw const FormatException('Invalid alert response');
    }
    return HerdGuardianAlertResponse(
      alertId: _requiredInt(json, 'alertId'),
      farmId: _requiredInt(json, 'farmId'),
      animalId: _requiredInt(json, 'animalId'),
      collarId: _optionalInt(json, 'collarId'),
      state: _requiredString(json, 'state'),
      createdAt: _requiredDateTime(json, 'createdAt'),
      acknowledgedAt: _optionalDateTime(json, 'acknowledgedAt'),
      resolvedAt: _optionalDateTime(json, 'resolvedAt'),
      evidence: HerdGuardianDetectionResponse.fromJson(evidence),
      supportingDetectionCount: _requiredInt(json, 'supportingDetectionCount'),
      responses: rawResponses
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid alert response history');
            }
            return HerdGuardianAlertResponseItem.fromJson(item);
          })
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => {
    'alertId': alertId,
    'farmId': farmId,
    'animalId': animalId,
    'collarId': collarId,
    'state': state,
    'createdAt': _dateTimeToJson(createdAt),
    'acknowledgedAt': _optionalDateTimeToJson(acknowledgedAt),
    'resolvedAt': _optionalDateTimeToJson(resolvedAt),
    'evidence': evidence.toJson(),
    'supportingDetectionCount': supportingDetectionCount,
    'responses': responses
        .map((response) => response.toJson())
        .toList(growable: false),
  };
}

class SmartResponseAttemptResponse {
  const SmartResponseAttemptResponse({
    required this.attemptId,
    required this.attemptNumber,
    required this.outcome,
    required this.resultCode,
    required this.startedAt,
    required this.completedAt,
  });

  final int attemptId;
  final int attemptNumber;
  final String outcome;
  final String? resultCode;
  final DateTime startedAt;
  final DateTime? completedAt;

  factory SmartResponseAttemptResponse.fromJson(Map<String, dynamic> json) =>
      SmartResponseAttemptResponse(
        attemptId: _requiredInt(json, 'attemptId'),
        attemptNumber: _requiredInt(json, 'attemptNumber'),
        outcome: _requiredString(json, 'outcome'),
        resultCode: _optionalString(json, 'resultCode'),
        startedAt: _requiredDateTime(json, 'startedAt'),
        completedAt: _optionalDateTime(json, 'completedAt'),
      );

  Map<String, Object?> toJson() => {
    'attemptId': attemptId,
    'attemptNumber': attemptNumber,
    'outcome': outcome,
    'resultCode': resultCode,
    'startedAt': _dateTimeToJson(startedAt),
    'completedAt': _optionalDateTimeToJson(completedAt),
  };
}

class SmartResponseNotificationResponse {
  const SmartResponseNotificationResponse({
    required this.notificationId,
    required this.farmId,
    required this.alertId,
    required this.channel,
    required this.status,
    required this.escalationStep,
    required this.scheduledAt,
    required this.nextAttemptAt,
    required this.createdAt,
    required this.readAt,
    required this.confirmedDeliveredAt,
    required this.attemptCount,
    required this.attempts,
  });

  final int notificationId;
  final int farmId;
  final int alertId;
  final String channel;
  final String status;
  final int escalationStep;
  final DateTime scheduledAt;
  final DateTime nextAttemptAt;
  final DateTime createdAt;
  final DateTime? readAt;
  final DateTime? confirmedDeliveredAt;
  final int attemptCount;
  final List<SmartResponseAttemptResponse> attempts;

  factory SmartResponseNotificationResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawAttempts = json['attempts'];
    if (rawAttempts is! List) {
      throw const FormatException('Invalid notification attempts');
    }
    return SmartResponseNotificationResponse(
      notificationId: _requiredInt(json, 'notificationId'),
      farmId: _requiredInt(json, 'farmId'),
      alertId: _requiredInt(json, 'alertId'),
      channel: _requiredString(json, 'channel'),
      status: _requiredString(json, 'status'),
      escalationStep: _requiredInt(json, 'escalationStep'),
      scheduledAt: _requiredDateTime(json, 'scheduledAt'),
      nextAttemptAt: _requiredDateTime(json, 'nextAttemptAt'),
      createdAt: _requiredDateTime(json, 'createdAt'),
      readAt: _optionalDateTime(json, 'readAt'),
      confirmedDeliveredAt: _optionalDateTime(json, 'confirmedDeliveredAt'),
      attemptCount: _requiredInt(json, 'attemptCount'),
      attempts: rawAttempts
          .map((attempt) {
            if (attempt is! Map<String, dynamic>) {
              throw const FormatException('Invalid notification attempt');
            }
            return SmartResponseAttemptResponse.fromJson(attempt);
          })
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => {
    'notificationId': notificationId,
    'farmId': farmId,
    'alertId': alertId,
    'channel': channel,
    'status': status,
    'escalationStep': escalationStep,
    'scheduledAt': _dateTimeToJson(scheduledAt),
    'nextAttemptAt': _dateTimeToJson(nextAttemptAt),
    'createdAt': _dateTimeToJson(createdAt),
    'readAt': _optionalDateTimeToJson(readAt),
    'confirmedDeliveredAt': _optionalDateTimeToJson(confirmedDeliveredAt),
    'attemptCount': attemptCount,
    'attempts': attempts.map((attempt) => attempt.toJson()).toList(),
  };
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value != null && value is! String) {
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return value as String?;
}

bool? _optionalBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value != null && value is! bool) {
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return value as bool?;
}

Object? _optionalScalar(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null || value is String || value is num || value is bool) {
    return value;
  }
  throw FormatException('Invalid $key in Herd Guardian response');
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return value.toInt();
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return value.toInt();
}

double? _optionalDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! num || !value.isFinite) {
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return value.toDouble();
}

DateTime _requiredDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  final parsed = value is String ? DateTime.tryParse(value) : null;
  if (parsed == null) {
    throw FormatException('Invalid $key in Herd Guardian response');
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
    throw FormatException('Invalid $key in Herd Guardian response');
  }
  return parsed.toUtc();
}

String _dateTimeToJson(DateTime value) => value.toUtc().toIso8601String();

String? _optionalDateTimeToJson(DateTime? value) =>
    value == null ? null : _dateTimeToJson(value);
