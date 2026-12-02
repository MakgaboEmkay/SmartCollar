from __future__ import annotations

import hashlib
import importlib.metadata
import json
import logging
from collections import defaultdict
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterable

import numpy as np
from sklearn.ensemble import IsolationForest

from .artifacts import ModelStore
from .config import Settings
from .features import FeatureEncoder
from .schemas import DataOrigin, TelemetrySample

logger = logging.getLogger("smartcollar_ml.training")


class InsufficientTrainingDataError(ValueError):
    pass


class DuplicateTelemetryError(ValueError):
    pass


@dataclass(frozen=True)
class TrainingSummary:
    farm_id: int
    animal_id: int
    origin: DataOrigin
    model_version: str
    sample_count: int
    evaluation: dict[str, object]

    def as_json(self) -> dict[str, object]:
        return {
            "farmId": self.farm_id,
            "animalId": self.animal_id,
            "trainingDataOrigin": self.origin,
            "modelVersion": self.model_version,
            "sampleCount": self.sample_count,
            "evaluation": self.evaluation,
        }


@dataclass(frozen=True)
class PreparedAnimalData:
    farm_id: int
    animal_id: int
    origin: DataOrigin
    all_samples: list[TelemetrySample]
    eligible_samples: list[TelemetrySample]
    training_rows: list[TelemetrySample]
    holdout_rows: list[TelemetrySample]
    excluded_count: int
    distinct_training_days: int


def load_jsonl(path: Path) -> list[TelemetrySample]:
    samples: list[TelemetrySample] = []
    with Path(path).open(encoding="utf-8") as file:
        for line_number, line in enumerate(file, start=1):
            if not line.strip():
                continue
            try:
                samples.append(TelemetrySample.model_validate_json(line))
            except ValueError as error:
                raise ValueError(f"Invalid telemetry JSON on line {line_number}") from error
    return samples


def train_models(
    samples: Iterable[TelemetrySample],
    origin: DataOrigin,
    store: ModelStore,
    settings: Settings,
) -> list[TrainingSummary]:
    all_samples = list(samples)
    if not all_samples:
        raise InsufficientTrainingDataError("The training dataset is empty")
    _reject_duplicate_events(all_samples)

    selected = [sample for sample in all_samples if sample.data_origin == origin]
    if not selected:
        raise InsufficientTrainingDataError(f"No {origin} telemetry exists in the training dataset")

    groups: dict[tuple[int, int], list[TelemetrySample]] = defaultdict(list)
    for sample in selected:
        groups[(sample.farm_id, sample.animal_id)].append(sample)

    prepared_groups = []
    for (farm_id, animal_id), group in sorted(groups.items()):
        group.sort(key=lambda sample: (sample.measured_at, str(sample.event_uuid)))
        prepared_groups.append(
            _prepare_animal_data(farm_id, animal_id, origin, group, settings)
        )
    return [
        _train_animal_model(prepared, store, settings)
        for prepared in prepared_groups
    ]


def evaluate_chronological_holdout(
    estimator: IsolationForest,
    holdout_matrix: np.ndarray,
) -> dict[str, object]:
    if holdout_matrix.shape[0] == 0:
        raise InsufficientTrainingDataError("Chronological holdout is empty")
    scores = -estimator.score_samples(holdout_matrix)
    predictions = estimator.predict(holdout_matrix)
    flagged_count = int(np.count_nonzero(predictions == -1))
    return {
        "method": "chronological_holdout",
        "labelledOutcomesUsed": False,
        "accuracy": None,
        "holdoutSampleCount": int(holdout_matrix.shape[0]),
        "flaggedSampleCount": flagged_count,
        "flaggedFraction": flagged_count / int(holdout_matrix.shape[0]),
        "anomalyScore": {
            "meaning": "Negative IsolationForest.score_samples; higher values indicate easier isolation.",
            "minimum": float(np.min(scores)),
            "median": float(np.median(scores)),
            "maximum": float(np.max(scores)),
        },
        "limitations": (
            "Unsupervised score distribution only; this is not accuracy, a calibrated probability, "
            "a disease diagnosis, or evidence of real-world predictive performance."
        ),
    }


def _prepare_animal_data(
    farm_id: int,
    animal_id: int,
    origin: DataOrigin,
    all_samples: list[TelemetrySample],
    settings: Settings,
) -> PreparedAnimalData:
    if len(all_samples) > 100_000:
        raise ValueError("Animal training group exceeds the 100000-row safety limit")
    eligible = [sample for sample in all_samples if sample.has_behavioral_observation()]
    excluded_count = len(all_samples) - len(eligible)
    eligible.sort(key=lambda sample: (sample.measured_at, str(sample.event_uuid)))

    split_at = int(len(eligible) * (1 - settings.holdout_fraction))
    training_rows = eligible[:split_at]
    holdout_rows = eligible[split_at:]
    if len(training_rows) < settings.min_training_samples or not holdout_rows:
        raise InsufficientTrainingDataError(
            f"Farm {farm_id}, animal {animal_id}: chronological fit partition needs at least "
            f"{settings.min_training_samples} usable rows and a non-empty holdout; "
            f"received {len(training_rows)} fit rows and {len(holdout_rows)} holdout rows"
        )
    distinct_days = {sample.measured_at.astimezone(timezone.utc).date() for sample in training_rows}
    if len(distinct_days) < settings.min_training_days:
        raise InsufficientTrainingDataError(
            f"Farm {farm_id}, animal {animal_id}: chronological fit partition spans "
            f"{len(distinct_days)} UTC days; at least {settings.min_training_days} are required"
        )
    return PreparedAnimalData(
        farm_id=farm_id,
        animal_id=animal_id,
        origin=origin,
        all_samples=all_samples,
        eligible_samples=eligible,
        training_rows=training_rows,
        holdout_rows=holdout_rows,
        excluded_count=excluded_count,
        distinct_training_days=len(distinct_days),
    )


def _train_animal_model(
    prepared: PreparedAnimalData,
    store: ModelStore,
    settings: Settings,
) -> TrainingSummary:
    farm_id = prepared.farm_id
    animal_id = prepared.animal_id
    origin = prepared.origin
    eligible = prepared.eligible_samples
    evaluation_encoder = FeatureEncoder.fit(prepared.training_rows)
    training_matrix = evaluation_encoder.transform(prepared.training_rows)
    holdout_matrix = evaluation_encoder.transform(prepared.holdout_rows)
    evaluation_estimator = _new_estimator(settings)
    evaluation_estimator.fit(training_matrix)
    evaluation = evaluate_chronological_holdout(evaluation_estimator, holdout_matrix)

    final_encoder = FeatureEncoder.fit(eligible)
    final_estimator = _new_estimator(settings)
    final_estimator.fit(final_encoder.transform(eligible))
    dataset_version = _dataset_version(prepared.all_samples)
    library_versions = {
        "scikit-learn": importlib.metadata.version("scikit-learn"),
        "numpy": importlib.metadata.version("numpy"),
    }
    model_version = _model_version(dataset_version, origin, settings, library_versions)
    training_period = {
        "from": min(sample.measured_at for sample in eligible).astimezone(timezone.utc).isoformat(),
        "to": max(sample.measured_at for sample in eligible).astimezone(timezone.utc).isoformat(),
    }
    metadata: dict[str, object] = {
        "modelVersion": model_version,
        "algorithm": "sklearn.ensemble.IsolationForest",
        "algorithmVersion": "if-v1",
        "farmId": farm_id,
        "animalId": animal_id,
        "trainingDataOrigin": origin,
        "trainingDatasetVersion": dataset_version,
        "trainedAt": datetime.now(timezone.utc).isoformat(),
        "trainingPeriod": training_period,
        "trainingSampleCount": len(eligible),
        "excludedNoBehavioralFeatureCount": prepared.excluded_count,
        "fitSampleCount": len(prepared.training_rows),
        "holdoutSampleCount": len(prepared.holdout_rows),
        "utcDaysInFitPartition": prepared.distinct_training_days,
        "trainingPolicy": {
            "minimumFitSamples": settings.min_training_samples,
            "minimumUtcDays": settings.min_training_days,
            "holdoutFraction": settings.holdout_fraction,
        },
        "collarIds": sorted({sample.collar_id for sample in eligible}),
        "assignmentIds": sorted({sample.assignment_id for sample in eligible}),
        "featureSchema": final_encoder.schema(),
        "featureProfile": {
            "numericMedians": final_encoder.medians,
            "numericMedianAbsoluteDeviations": final_encoder.median_absolute_deviations,
            "numericMissingRates": final_encoder.missing_rates,
            "gpsCenter": final_encoder.gps_center,
            "movementFrequencies": final_encoder.movement_frequencies,
            "movementMissingRate": final_encoder.movement_missing_rate,
        },
        "evaluation": evaluation,
        "estimatorParameters": {
            "nEstimators": settings.n_estimators,
            "contamination": "auto",
            "randomState": settings.random_state,
            "nJobs": 1,
        },
        "libraryVersions": library_versions,
    }
    store.save_candidate(
        farm_id,
        animal_id,
        origin,
        model_version,
        final_estimator,
        final_encoder,
        metadata,
    )
    logger.info(
        "training_candidate_created",
        extra={
            "event": "training_candidate_created",
            "model_version": model_version,
            "sample_count": len(eligible),
            "origin": origin,
        },
    )
    return TrainingSummary(farm_id, animal_id, origin, model_version, len(eligible), evaluation)


def _new_estimator(settings: Settings) -> IsolationForest:
    return IsolationForest(
        n_estimators=settings.n_estimators,
        contamination="auto",
        random_state=settings.random_state,
        n_jobs=1,
    )


def _reject_duplicate_events(samples: list[TelemetrySample]) -> None:
    event_keys = [(sample.collar_id, str(sample.event_uuid)) for sample in samples]
    if len(event_keys) != len(set(event_keys)):
        raise DuplicateTelemetryError(
            "Training input contains duplicate collar/event UUID pairs; remove retried records before fitting"
        )


def _dataset_version(samples: list[TelemetrySample]) -> str:
    canonical = [
        sample.model_dump(mode="json", by_alias=True)
        for sample in sorted(
            samples,
            key=lambda row: (row.farm_id, row.animal_id, row.measured_at, str(row.event_uuid)),
        )
    ]
    payload = json.dumps(canonical, sort_keys=True, separators=(",", ":"), allow_nan=False)
    return "sha256:" + hashlib.sha256(payload.encode("utf-8")).hexdigest()


def _model_version(
    dataset_version: str,
    origin: DataOrigin,
    settings: Settings,
    library_versions: dict[str, str],
) -> str:
    version_input = {
        "algorithm": "if-v1",
        "datasetVersion": dataset_version,
        "origin": origin,
        "nEstimators": settings.n_estimators,
        "randomState": settings.random_state,
        "holdoutFraction": settings.holdout_fraction,
        "libraryVersions": library_versions,
    }
    payload = json.dumps(version_input, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(payload.encode("utf-8")).hexdigest()[:16]
    return f"if-v1-{digest}"
