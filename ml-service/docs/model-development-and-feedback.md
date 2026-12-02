# Model evaluation and verified-outcome roadmap

## What this model does

The service trains one unsupervised scikit-learn Isolation Forest per farm, animal and origin. It uses a chronological holdout: earlier measurements fit the evaluation model, later measurements measure its score distribution and flagged fraction. The final candidate is then fitted on all eligible historical rows. Sample count, UTC training days, measurement window, feature schema, dataset hash, estimator parameters, library versions and holdout metrics are stored with each candidate.

The holdout contains no labels, so its flagged fraction and score distribution are descriptive diagnostics only. They are not predictive accuracy, sensitivity, specificity, calibrated probability or evidence that the model detects a disease or predator. A model candidate must be explicitly reviewed and promoted; training never changes the active pointer.

## Data provenance and isolation

- Training rows must come from persisted backend history and include their historical assignment. A reassigned collar may contribute readings to multiple animal models only under the matching historical assignment.
- Models are partitioned by farm, animal and data origin. Physical and simulated observations are never combined in one estimator.
- `measuredAt` defines temporal order and training period; `receivedAt` is retained as provenance for late data. Late readings do not imply an active emergency.
- Duplicate `(collarId, eventUuid)` rows are rejected rather than overweighted.
- A row without usable behavior measurements is excluded and counted; if the fit partition is below the configured sample/day minimum, training fails explicitly.
- Artifact metadata stores identifiers, aggregate feature profiles and data hashes—not raw event payloads. Model artifacts should be access-controlled, backed up and treated as sensitive derived data.

## Missing sensors and explanations

The feature matrix uses only values observed during fit. Null activity/temperature/GPS values stay null in source data; median values are used only for model matrix construction, alongside missingness indicators. GPS coordinates without a valid fix do not create movement features. Current behavior fields include activity, temperature, per-animal GPS displacement, movement state and UTC hour-of-day. Battery and communications are intentionally outside the behavior model.

Feature evidence reports current numeric observations and their training median, MAD-based descriptive deviation, or missingness; categorical movement evidence reports training frequency. Isolation Forest does not provide causal feature attributions. These descriptions must not be presented as such.

## Feedback governance for future supervised work

No feedback ingestion or supervised model is implemented. A future backend-owned feedback record should include at least:

- Farm, animal, detection, telemetry event and model-version references.
- Outcome label and label taxonomy version, with `reported` versus `verified` status.
- Provenance of the label (farmer, veterinarian, laboratory, or other authorized source), author role/identity reference, and recorded/verified timestamps.
- Supporting evidence references and an audit trail for corrections or retractions.
- Consent, retention and access controls appropriate to health-related livestock records.

Only appropriately verified labels should enter a versioned supervised dataset. Dataset construction must prevent animal/farm leakage across splits and account for time, collar reassignment, repeated animals and class imbalance. Evaluate candidate disease-risk or predator-risk models against independently verified outcomes, report calibration and subgroup limitations where sample sizes support them, and require explicit human promotion. Never train or deploy automatically from unverified farmer feedback.

## Before production

1. Collect and quality-check longitudinal telemetry from real deployments with validated historical animal assignments and trustworthy physical/simulated origin.
2. Define animal- and farm-level temporal validation that prevents repeated readings from the same animal leaking across training and test periods.
3. Obtain veterinarian-verified health outcomes and separately documented predator incidents before evaluating supervised disease/predator models.
4. Compare the ML output with existing rule-based Herd Guardian detections in shadow mode; measure operational false-alert burden and drift before alert integration.
5. Add Spring-owned persistence, authorization checks, idempotency, audit, retention and model rollback procedures before using model output to influence alerts.
6. Validate artifacts, dependency versions, service authentication, network isolation, resource limits, monitoring and incident response in the target deployment environment.
