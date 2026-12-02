import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/features/herd_guardian/data/herd_guardian_models.dart';

void main() {
  test('baseline model preserves nullable measurements and timestamps', () {
    final response = AnimalBaselineResponse.fromJson(_baselineJson());

    expect(response.farmId, 7);
    expect(response.animalId, 72);
    expect(response.status, 'PARTIAL');
    expect(response.latestMeasurementAt, DateTime.utc(2026, 12, 1, 10));
    expect(response.metrics.first.sampleCount, 8);
    expect(response.metrics.first.median, 38.2);
    expect(response.metrics.last.median, isNull);
    expect(response.toJson(), _baselineJson());
  });

  test('detection supports missing expected numeric comparisons', () {
    final detection = HerdGuardianDetectionResponse.fromJson(_detectionJson());

    expect(detection.category, 'MOVEMENT_STATE_DEVIATION');
    expect(detection.observedValue, 'ACTIVE');
    expect(detection.expectedMedian, isNull);
    expect(detection.collarId, 19);
    expect(detection.historical, isFalse);
    expect(detection.source, 'RULE_BASED');
    expect(detection.mlAssessment, isNull);
    expect(detection.toJson(), _detectionJson());
  });

  test(
    'ML assessment preserves evidence, provenance, timestamps and score',
    () {
      final assessment = HerdGuardianMlAssessmentResponse.fromJson(
        _mlAssessmentJson(),
      );

      expect(assessment.status, 'COMPLETED');
      expect(assessment.anomalyScore, 0.42);
      expect(assessment.calibratedProbability, isFalse);
      expect(assessment.featureDeviations.single.observedValue, 50.0);
      expect(assessment.trainingDataOrigin, 'PHYSICAL');
      expect(assessment.modelTrainedAt, DateTime.utc(2026, 11, 30, 10));
      expect(assessment.toJson(), _mlAssessmentJson());
    },
  );

  test(
    'ML assessment accepts absent optional fields without inventing values',
    () {
      final json = {
        ..._mlAssessmentJson(),
        'status': 'SERVICE_UNAVAILABLE',
        'failureCode': 'SERVICE_UNAVAILABLE',
        'modelVersion': null,
        'anomalyScore': null,
        'riskCategory': null,
        'featureDeviations': [],
        'trainingDataOrigin': null,
        'trainingDatasetVersion': null,
        'trainingSampleCount': null,
        'calibratedProbability': null,
        'modelTrainedAt': null,
        'trainingPeriodStart': null,
        'trainingPeriodEnd': null,
        'receivedAt': null,
      };
      json.remove('trainingSampleCount');
      json.remove('receivedAt');
      final assessment = HerdGuardianMlAssessmentResponse.fromJson(json);

      expect(assessment.anomalyScore, isNull);
      expect(assessment.modelVersion, isNull);
      expect(assessment.featureDeviations, isEmpty);
      expect(assessment.trainingSampleCount, isNull);
      expect(assessment.receivedAt, isNull);
    },
  );

  test(
    'all backend assessment statuses deserialize without score fallbacks',
    () {
      for (final status in [
        'COMPLETED',
        'INSUFFICIENT_HISTORY',
        'MODEL_NOT_READY',
        'MODEL_STALE',
        'SERVICE_UNAVAILABLE',
        'INVALID_RESPONSE',
      ]) {
        final assessment = HerdGuardianMlAssessmentResponse.fromJson({
          ..._mlAssessmentJson(),
          'status': status,
          if (status != 'COMPLETED') 'anomalyScore': null,
        });

        expect(assessment.status, status);
        if (status != 'COMPLETED') {
          expect(assessment.anomalyScore, isNull);
        }
      }
    },
  );

  test(
    'alert includes lifecycle state, primary evidence and response history',
    () {
      final alert = HerdGuardianAlertResponse.fromJson(_alertJson());

      expect(alert.state, 'ACKNOWLEDGED');
      expect(alert.acknowledgedAt, DateTime.utc(2026, 12, 1, 10, 5));
      expect(alert.resolvedAt, isNull);
      expect(alert.evidence.detectionId, 91);
      expect(alert.supportingDetectionCount, 2);
      expect(alert.responses.single.note, 'Checked');
      expect(alert.toJson(), _alertJson());
    },
  );

  test(
    'SmartResponse notification preserves queued and unconfirmed delivery',
    () {
      final notification = SmartResponseNotificationResponse.fromJson(
        _notificationJson(),
      );

      expect(notification.channel, 'SMS');
      expect(notification.status, 'QUEUED');
      expect(notification.confirmedDeliveredAt, isNull);
      expect(notification.attempts.single.outcome, 'RETRYABLE_FAILURE');
      expect(notification.toJson(), _notificationJson());
    },
  );

  test(
    'rejects malformed types rather than silently coercing backend data',
    () {
      expect(
        () => AnimalBaselineResponse.fromJson({
          ..._baselineJson(),
          'metrics': 'not a list',
        }),
        throwsFormatException,
      );
      expect(
        () => HerdGuardianDetectionResponse.fromJson({
          ..._detectionJson(),
          'supportingSampleCount': 1.5,
        }),
        throwsFormatException,
      );
    },
  );
}

Map<String, Object?> _baselineJson() => {
  'farmId': 7,
  'animalId': 72,
  'algorithmVersion': 'v1',
  'status': 'PARTIAL',
  'windowStart': '2026-09-02T10:00:00.000Z',
  'windowEnd': '2026-12-01T10:00:00.000Z',
  'latestMeasurementAt': '2026-12-01T10:00:00.000Z',
  'createdAt': '2026-12-01T10:00:01.000Z',
  'updatedAt': '2026-12-01T10:00:01.000Z',
  'metrics': [
    {
      'metric': 'TEMPERATURE_C',
      'unit': '°C',
      'utcHour': null,
      'categoryValue': null,
      'sampleCount': 8,
      'occurrenceCount': 0,
      'status': 'INSUFFICIENT_DATA',
      'confidence': 'INSUFFICIENT_DATA',
      'confidenceBasis': 'SAMPLE_COUNT_ONLY',
      'median': 38.2,
      'medianAbsoluteDeviation': 0.1,
      'expectedLowerBound': 37.9,
      'expectedUpperBound': 38.5,
      'centerLatitude': null,
      'centerLongitude': null,
    },
    {
      'metric': 'MOVEMENT_STATE',
      'unit': 'state',
      'utcHour': null,
      'categoryValue': 'RESTING',
      'sampleCount': 0,
      'occurrenceCount': 0,
      'status': 'INSUFFICIENT_DATA',
      'confidence': 'INSUFFICIENT_DATA',
      'confidenceBasis': 'SAMPLE_COUNT_ONLY',
      'median': null,
      'medianAbsoluteDeviation': null,
      'expectedLowerBound': null,
      'expectedUpperBound': null,
      'centerLatitude': null,
      'centerLongitude': null,
    },
  ],
};

Map<String, Object?> _detectionJson() => {
  'detectionId': 91,
  'readingId': 44,
  'eventUuid': 'event-44',
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'category': 'MOVEMENT_STATE_DEVIATION',
  'observedValue': 'ACTIVE',
  'unit': 'state',
  'expectedMedian': null,
  'expectedLowerBound': null,
  'expectedUpperBound': null,
  'deviationMagnitude': null,
  'severity': 'MODERATE',
  'confidence': 'LOW',
  'supportingSampleCount': 10,
  'measuredAt': '2026-12-01T10:00:00.000Z',
  'detectedAt': '2026-12-01T10:00:02.000Z',
  'historical': false,
  'explanation': 'Observed movement differed from this animal’s baseline.',
  'source': 'RULE_BASED',
  'mlAssessment': null,
};

Map<String, Object?> _mlAssessmentJson() => {
  'assessmentId': 109,
  'readingId': 44,
  'eventUuid': 'event-44',
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'assignmentId': 24,
  'status': 'COMPLETED',
  'failureCode': null,
  'modelVersion': 'if-v1-0123456789abcdef',
  'anomalyScore': 0.42,
  'riskCategory': 'ANOMALOUS_PATTERN',
  'featureDeviations': [
    {
      'feature': 'activityPercent',
      'unit': '%',
      'observedValue': 50.0,
      'trainingMedian': 35.0,
      'differenceFromMedian': 15.0,
      'robustZScore': 1.2,
      'missing': false,
      'trainingMissingRate': 0.0,
      'trainingFrequency': null,
      'unseenCategory': false,
    },
  ],
  'explanation': 'Unusual activity pattern, not a diagnosis.',
  'dataOrigin': 'PHYSICAL',
  'trainingDataOrigin': 'PHYSICAL',
  'trainingDatasetVersion': 'sha256:${List.filled(64, 'a').join()}',
  'trainingSampleCount': 100,
  'calibratedProbability': false,
  'modelTrainedAt': '2026-11-30T10:00:00.000Z',
  'trainingPeriodStart': '2026-11-01T10:00:00.000Z',
  'trainingPeriodEnd': '2026-11-29T10:00:00.000Z',
  'measuredAt': '2026-12-01T10:00:00.000Z',
  'receivedAt': '2026-12-01T10:00:01.000Z',
  'assessedAt': '2026-12-01T10:00:02.000Z',
};

Map<String, Object?> _alertJson() => {
  'alertId': 501,
  'farmId': 7,
  'animalId': 72,
  'collarId': 19,
  'state': 'ACKNOWLEDGED',
  'createdAt': '2026-12-01T10:00:02.000Z',
  'acknowledgedAt': '2026-12-01T10:05:00.000Z',
  'resolvedAt': null,
  'evidence': _detectionJson(),
  'supportingDetectionCount': 2,
  'responses': [
    {
      'responseId': 3,
      'userId': 10,
      'action': 'ACKNOWLEDGE',
      'note': 'Checked',
      'createdAt': '2026-12-01T10:05:00.000Z',
    },
  ],
};

Map<String, Object?> _notificationJson() => {
  'notificationId': 801,
  'farmId': 7,
  'alertId': 501,
  'channel': 'SMS',
  'status': 'QUEUED',
  'escalationStep': 1,
  'scheduledAt': '2026-12-01T10:00:02.000Z',
  'nextAttemptAt': '2026-12-01T10:05:02.000Z',
  'createdAt': '2026-12-01T10:00:02.000Z',
  'readAt': null,
  'confirmedDeliveredAt': null,
  'attemptCount': 1,
  'attempts': [
    {
      'attemptId': 91,
      'attemptNumber': 1,
      'outcome': 'RETRYABLE_FAILURE',
      'resultCode': 'PROVIDER_UNAVAILABLE',
      'startedAt': '2026-12-01T10:00:02.000Z',
      'completedAt': '2026-12-01T10:00:03.000Z',
    },
  ],
};
