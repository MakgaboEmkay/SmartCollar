from __future__ import annotations

import math
from typing import Literal

from .artifacts import ModelStore
from .schemas import (
    DataProvenance,
    InferenceResponse,
    TelemetrySample,
    UncertaintyInfo,
)


class NoBehavioralFeaturesError(ValueError):
    pass


def infer(sample: TelemetrySample, store: ModelStore) -> InferenceResponse:
    if not sample.has_behavioral_observation():
        raise NoBehavioralFeaturesError(
            "At least one activity, temperature, valid GPS fix, or known movement-state value is required"
        )

    estimator, encoder, metadata = store.load_active(
        sample.farm_id,
        sample.animal_id,
        sample.data_origin,
    )
    transformed = encoder.transform([sample])
    prediction = int(estimator.predict(transformed)[0])
    anomaly_score = float(-estimator.score_samples(transformed)[0])
    if not math.isfinite(anomaly_score):
        raise RuntimeError("The trained model returned a non-finite anomaly score")

    category: Literal["ANOMALOUS_PATTERN", "NO_ANOMALY_FLAG"] = (
        "ANOMALOUS_PATTERN" if prediction == -1 else "NO_ANOMALY_FLAG"
    )
    if category == "ANOMALOUS_PATTERN":
        explanation = (
            "The trained individual-animal Isolation Forest marked this observation as unusual "
            "relative to its training patterns. This is a non-diagnostic indicator, not a disease "
            "or predator-attack determination."
        )
    else:
        explanation = (
            "The trained individual-animal Isolation Forest did not flag this observation against "
            "its training patterns. This does not establish that the animal is healthy or safe."
        )

    return InferenceResponse(
        animalId=sample.animal_id,
        farmId=sample.farm_id,
        collarId=sample.collar_id,
        assignmentId=sample.assignment_id,
        eventUuid=sample.event_uuid,
        modelVersion=metadata["modelVersion"],
        modelTrainedAt=metadata["trainedAt"],
        trainingPeriodStart=metadata["trainingPeriod"]["from"],
        trainingPeriodEnd=metadata["trainingPeriod"]["to"],
        anomalyScore=anomaly_score,
        riskCategory=category,
        featureDeviations=encoder.explain(sample),
        explanation=explanation,
        uncertainty=UncertaintyInfo(
            calibratedProbability=False,
            message=(
                "Isolation Forest anomaly scores are not probabilities. This model has no "
                "verified clinical labels and cannot diagnose disease or predict predator attacks."
            ),
            trainingSampleCount=metadata["trainingSampleCount"],
        ),
        provenance=DataProvenance(
            observedDataOrigin=sample.data_origin,
            trainingDataOrigin=metadata["trainingDataOrigin"],
            trainingDatasetVersion=metadata["trainingDatasetVersion"],
            measuredAt=sample.measured_at,
            receivedAt=sample.received_at,
            assignmentId=sample.assignment_id,
            collarId=sample.collar_id,
            isSimulated=sample.data_origin == "SIMULATED",
        ),
    )
