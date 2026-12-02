# Spring Boot ↔ ML service contract

## Current backend facts

The existing telemetry response is `TelemetryReadingResponse`: it contains event UUID, measurement/receipt timestamps, sensor values, data origin and an optional nested historical assignment (`assignmentId`, `animalId`, assignment times). The existing history endpoint is:

```text
GET /api/farms/{farmId}/collars/{collarId}/telemetry
```

The route is farm-authorized, paginated, and returns persisted readings. The response item itself does not include `farmId` or `collarId`; Spring knows those from the authorized request path. A reading without a resolved historical assignment has no `animalAssignment` and must not be sent to an animal-specific model. The telemetry ingestion service derives `dataOrigin` from the registered collar; the Unity payload does not authoritatively set it.

Herd Guardian currently calculates median/MAD baselines and rule-based detections in Spring. It only processes readings whose persisted origin is `PHYSICAL`. There is no existing HTTP integration to Python, no ML result persistence, and no ML model migration in this phase.

## Request

Spring should flatten a persisted history item only after confirming the historical assignment:

```json
{
  "observation": {
    "farmId": 12,
    "animalId": 34,
    "collarId": 56,
    "assignmentId": 78,
    "eventUuid": "97f2ca8b-77c1-4cf3-95e0-57ebc4da6d7f",
    "measuredAt": "2026-01-03T08:30:00Z",
    "receivedAt": "2026-01-03T08:30:04Z",
    "dataOrigin": "PHYSICAL",
    "gpsLatitude": -25.7479,
    "gpsLongitude": 28.2293,
    "gpsFixStatus": "FIX_3D",
    "activityPercent": 41.5,
    "movementState": "WALKING",
    "temperatureC": 38.2,
    "batteryPercent": 82.5,
    "batteryCondition": "NORMAL",
    "loraCommunicationStatus": "CONNECTED",
    "loraRssiDbm": -85,
    "esp32Status": "OK",
    "schemaVersion": 1
  }
}
```

Call the internal service with `X-ML-Service-Key`, supplied from a secret manager, and `POST /v1/inference`. The service key authenticates only the backend-to-service connection; it does not replace farm authorization. Never forward a user-provided farm, animal, assignment, or origin as authoritative context.

## Response

The response includes the same farm/animal/assignment/reading identity, `modelVersion`, model training time and training-period bounds, a model-derived `anomalyScore`, `riskCategory` (`ANOMALOUS_PATTERN` or `NO_ANOMALY_FLAG`), per-feature evidence, a non-diagnostic explanation, explicit uncalibrated-score uncertainty, and training/observation provenance. Spring can use the training times to reject stale models. The score is not a calibrated probability. The feature evidence is descriptive, not a causal explanation.

Spring should compare the response identities with its original persisted reading and assignment, reject mismatches/non-finite values, and treat all ML output as untrusted input. An absent model returns `503`; Spring must not substitute a fixed rule, fabricated score, or success-shaped default.

## Responsibility and integration boundary

- Spring remains the authority for authentication, farm authorization, historical assignment lookup, device origin, persisted detections, alert deduplication/lifecycle, farmer responses and SmartResponse.
- Python has no database credentials or farm authorization logic. It returns an inference result only; it cannot create alerts or notify farmers.
- Keep the existing rule-based Herd Guardian path intact until a separately reviewed integration can coexist with it. An ML model must not silently replace existing detections.
- Prefer an after-commit/outbox workflow for service calls rather than making an external HTTP call inside the telemetry persistence transaction. Deduplicate processing in Spring by persisted reading identity plus model version.
- The Spring HTTP client, timeout/retry policy, persistence schema, model-version lifecycle, and endpoint authorization configuration remain future backend work. No backend code or Flyway migration was changed here.

The Python API also supports separately trained `SIMULATED` artifacts for isolated testing. Production Spring alert processing must not pass simulated readings into physical-animal risk workflows.
