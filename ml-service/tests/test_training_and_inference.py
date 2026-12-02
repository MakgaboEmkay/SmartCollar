from __future__ import annotations

from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import UUID

import numpy as np
import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from smartcollar_ml.api import create_app
from smartcollar_ml.artifacts import ActiveModelNotFoundError, ModelStore
from smartcollar_ml.cli import build_parser
from smartcollar_ml.config import Settings
from smartcollar_ml.features import FeatureEncoder
from smartcollar_ml.inference import infer
from smartcollar_ml.schemas import TelemetrySample
from smartcollar_ml.training import InsufficientTrainingDataError, train_models


def test_training_creates_evaluated_unpromoted_isolation_forest_candidate(tmp_path: Path) -> None:
    store = ModelStore(tmp_path)
    settings = _test_settings(tmp_path)

    summaries = train_models(make_samples(), "PHYSICAL", store, settings)

    assert len(summaries) == 1
    summary = summaries[0]
    metadata = store.candidate_metadata(12, 34, "PHYSICAL", summary.model_version)
    assert metadata["algorithm"] == "sklearn.ensemble.IsolationForest"
    assert metadata["evaluation"]["method"] == "chronological_holdout"
    assert metadata["evaluation"]["labelledOutcomesUsed"] is False
    assert metadata["evaluation"]["accuracy"] is None
    assert metadata["trainingSampleCount"] == summary.sample_count
    assert metadata["trainingDataOrigin"] == "PHYSICAL"
    assert "battery_percent" not in metadata["featureSchema"]["numericFeatures"]
    assert not (tmp_path / "12" / "34" / "PHYSICAL" / "current.json").exists()
    assert (tmp_path / "12" / "34" / "PHYSICAL" / f"{summary.model_version}.joblib").is_file()


def test_insufficient_training_data_does_not_create_candidate(tmp_path: Path) -> None:
    store = ModelStore(tmp_path)

    with pytest.raises(InsufficientTrainingDataError, match="fit partition"):
        train_models(make_samples(18), "PHYSICAL", store, _test_settings(tmp_path))

    assert not (tmp_path / "12" / "34" / "PHYSICAL").exists()


def test_insufficient_animal_group_does_not_leave_partial_candidates(tmp_path: Path) -> None:
    samples = make_samples() + make_samples(18, animal_id=35, uuid_offset=5000)

    with pytest.raises(InsufficientTrainingDataError, match="fit partition"):
        train_models(samples, "PHYSICAL", ModelStore(tmp_path), _test_settings(tmp_path))

    assert not (tmp_path / "12" / "34" / "PHYSICAL").exists()
    assert not (tmp_path / "12" / "35" / "PHYSICAL").exists()


def test_missing_sensor_values_remain_missing_and_transform_finitely(tmp_path: Path) -> None:
    samples = make_samples()
    for index, sample in enumerate(samples):
        if index % 4 == 0:
            samples[index] = sample.model_copy(update={"activity_percent": None})
        if index % 6 == 0:
            samples[index] = samples[index].model_copy(update={"temperature_c": None})
    store = ModelStore(tmp_path)
    summary = train_models(samples, "PHYSICAL", store, _test_settings(tmp_path))[0]
    store.promote(12, 34, "PHYSICAL", summary.model_version)

    transformed = FeatureEncoder.fit(samples).transform(samples)
    result = infer(samples[0], store)
    activity_evidence = next(item for item in result.feature_deviations if item.feature == "activityPercent")

    assert np.isfinite(transformed).all()
    assert activity_evidence.missing is True
    assert activity_evidence.observed_value is None
    assert activity_evidence.training_missing_rate is not None


def test_timezone_naive_or_invalid_measurement_timestamp_is_rejected() -> None:
    payload = sample_payload()
    payload["measuredAt"] = "2026-01-01T10:00:00"

    with pytest.raises(ValidationError, match="timezone"):
        TelemetrySample.model_validate(payload)

    payload["measuredAt"] = "not-a-timestamp"
    with pytest.raises(ValidationError):
        TelemetrySample.model_validate(payload)


def test_models_are_individual_to_farm_animal_and_not_shared_between_animals(tmp_path: Path) -> None:
    low_activity = make_samples(animal_id=34, activity_center=25.0)
    high_activity = make_samples(animal_id=35, activity_center=80.0, uuid_offset=5000)
    store = ModelStore(tmp_path)

    summaries = train_models(
        low_activity + high_activity,
        "PHYSICAL",
        store,
        _test_settings(tmp_path),
    )

    assert {summary.animal_id for summary in summaries} == {34, 35}
    low_metadata = store.candidate_metadata(12, 34, "PHYSICAL", next(
        summary.model_version for summary in summaries if summary.animal_id == 34
    ))
    high_metadata = store.candidate_metadata(12, 35, "PHYSICAL", next(
        summary.model_version for summary in summaries if summary.animal_id == 35
    ))
    low_encoder = low_metadata["featureProfile"]
    high_encoder = high_metadata["featureProfile"]
    assert low_metadata["animalId"] == 34
    assert high_metadata["animalId"] == 35
    assert (tmp_path / "12" / "34" / "PHYSICAL").is_dir()
    assert (tmp_path / "12" / "35" / "PHYSICAL").is_dir()
    assert low_encoder != high_encoder


def test_model_persistence_promotion_and_inference_response_provenance(tmp_path: Path) -> None:
    store = ModelStore(tmp_path)
    summary = train_models(make_samples(), "PHYSICAL", store, _test_settings(tmp_path))[0]
    store.promote(12, 34, "PHYSICAL", summary.model_version)

    result = infer(make_samples()[-1], store)
    payload = result.model_dump(by_alias=True, mode="json")

    assert payload["modelVersion"] == summary.model_version
    assert payload["modelTrainedAt"] is not None
    assert payload["trainingPeriodStart"] is not None
    assert payload["trainingPeriodEnd"] is not None
    assert payload["animalId"] == 34
    assert payload["farmId"] == 12
    assert payload["riskCategory"] in {"ANOMALOUS_PATTERN", "NO_ANOMALY_FLAG"}
    assert payload["anomalyScore"] >= 0
    assert payload["uncertainty"]["calibratedProbability"] is False
    assert payload["provenance"]["observedDataOrigin"] == "PHYSICAL"
    assert payload["provenance"]["trainingDataOrigin"] == "PHYSICAL"
    assert payload["provenance"]["isSimulated"] is False
    assert "not a disease" in payload["explanation"]


def test_simulated_training_is_separate_and_cannot_serve_physical_inference(tmp_path: Path) -> None:
    samples = make_samples()
    simulated = [
        sample.model_copy(update={"data_origin": "SIMULATED"})
        for sample in make_samples(uuid_offset=10000)
    ]
    store = ModelStore(tmp_path)
    summary = train_models(samples + simulated, "SIMULATED", store, _test_settings(tmp_path))[0]
    metadata = store.candidate_metadata(12, 34, "SIMULATED", summary.model_version)
    store.promote(12, 34, "SIMULATED", summary.model_version)

    assert metadata["trainingDataOrigin"] == "SIMULATED"
    simulated_result = infer(simulated[-1], store)
    assert simulated_result.provenance.is_simulated is True
    with pytest.raises(ActiveModelNotFoundError):
        infer(samples[-1], store)


def test_api_health_auth_and_inference_schema(tmp_path: Path) -> None:
    store = ModelStore(tmp_path)
    summary = train_models(make_samples(), "PHYSICAL", store, _test_settings(tmp_path))[0]
    store.promote(12, 34, "PHYSICAL", summary.model_version)
    app = create_app(
        Settings(
            model_dir=tmp_path,
            service_api_key="backend-test-key",
            min_training_samples=24,
            min_training_days=5,
            holdout_fraction=0.2,
            n_estimators=64,
            random_state=13,
        )
    )

    with TestClient(app) as client:
        assert client.get("/healthz").json() == {"status": "ok", "service": "smartcollar-ml"}
        unauthorized = client.post(
            "/v1/inference",
            json={"observation": sample_payload()},
        )
        assert unauthorized.status_code == 401
        response = client.post(
            "/v1/inference",
            headers={"X-ML-Service-Key": "backend-test-key"},
            json={"observation": make_samples()[-1].model_dump(mode="json", by_alias=True)},
        )

    assert response.status_code == 200
    body = response.json()
    assert body["modelVersion"] == summary.model_version
    assert body["modelTrainedAt"] is not None
    assert body["trainingPeriodStart"] is not None
    assert body["trainingPeriodEnd"] is not None
    assert body["provenance"]["observedDataOrigin"] == "PHYSICAL"
    assert "trainingDataOrigin" in body["provenance"]
    assert "featureDeviations" in body


def test_api_does_not_claim_unpromoted_models_are_operational(tmp_path: Path) -> None:
    app = create_app(
        Settings(
            model_dir=tmp_path,
            service_api_key="backend-test-key",
            min_training_samples=24,
            min_training_days=5,
            holdout_fraction=0.2,
            n_estimators=64,
            random_state=13,
        )
    )

    with TestClient(app) as client:
        response = client.post(
            "/v1/inference",
            headers={"X-ML-Service-Key": "backend-test-key"},
            json={"observation": sample_payload()},
        )

    assert response.status_code == 503
    assert response.json()["detail"] == "No promoted model is available for this animal and telemetry origin"


def test_training_version_and_inference_are_reproducible(tmp_path: Path) -> None:
    samples = make_samples()
    first_store = ModelStore(tmp_path / "first")
    second_store = ModelStore(tmp_path / "second")
    settings = _test_settings(tmp_path)
    first = train_models(samples, "PHYSICAL", first_store, settings)[0]
    second = train_models(samples, "PHYSICAL", second_store, settings)[0]
    first_store.promote(12, 34, "PHYSICAL", first.model_version)
    second_store.promote(12, 34, "PHYSICAL", second.model_version)

    assert first.model_version == second.model_version
    assert infer(samples[-1], first_store).anomaly_score == infer(samples[-1], second_store).anomaly_score


def test_rows_without_behavioral_sensor_data_are_not_trained_or_inferred(tmp_path: Path) -> None:
    blank = make_samples(1)[0].model_copy(
        update={
            "activity_percent": None,
            "temperature_c": None,
            "gps_latitude": None,
            "gps_longitude": None,
            "gps_fix_status": "NO_FIX",
            "movement_state": "UNKNOWN",
        }
    )

    with pytest.raises(InsufficientTrainingDataError):
        train_models([blank], "PHYSICAL", ModelStore(tmp_path), _test_settings(tmp_path))
    with pytest.raises(ValueError, match="At least one"):
        infer(blank, ModelStore(tmp_path))


def test_training_rejects_retried_duplicate_event_rows(tmp_path: Path) -> None:
    sample = make_samples(1)[0]

    with pytest.raises(ValueError, match="duplicate collar/event UUID"):
        train_models([sample, sample], "PHYSICAL", ModelStore(tmp_path), _test_settings(tmp_path))


def test_model_version_validation_prevents_path_traversal(tmp_path: Path) -> None:
    with pytest.raises(ValueError, match="Invalid model version"):
        ModelStore(tmp_path).candidate_metadata(12, 34, "PHYSICAL", "../../current")


def test_promote_command_accepts_a_single_model_version_argument() -> None:
    arguments = build_parser().parse_args(
        [
            "promote",
            "--farm-id",
            "12",
            "--animal-id",
            "34",
            "--origin",
            "PHYSICAL",
            "--model-version",
            "if-v1-candidate",
        ]
    )

    assert arguments.model_version == "if-v1-candidate"


def make_samples(
    count: int = 100,
    animal_id: int = 34,
    activity_center: float = 35.0,
    uuid_offset: int = 0,
) -> list[TelemetrySample]:
    origin_time = datetime(2026, 1, 1, 4, tzinfo=timezone.utc)
    samples = []
    for index in range(count):
        timestamp = origin_time + timedelta(hours=4 * index)
        latitude = -25.7479 + np.sin(index / 8) * 0.00005
        longitude = 28.2293 + np.cos(index / 9) * 0.00005
        has_fix = index % 7 != 0
        samples.append(
            TelemetrySample(
                farmId=12,
                animalId=animal_id,
                collarId=1000 + animal_id,
                assignmentId=2000 + animal_id,
                eventUuid=UUID(int=uuid_offset + index + 1),
                measuredAt=timestamp,
                receivedAt=timestamp + timedelta(seconds=2),
                dataOrigin="PHYSICAL",
                gpsLatitude=float(latitude) if has_fix else None,
                gpsLongitude=float(longitude) if has_fix else None,
                gpsFixStatus="FIX_3D" if has_fix else "NO_FIX",
                activityPercent=float(activity_center + 12 * np.sin(index / 6)),
                movementState=("RESTING", "WALKING", "ACTIVE")[index % 3],
                temperatureC=float(30 + 0.4 * np.sin(index / 11)),
                batteryPercent=80.0,
                batteryCondition="NORMAL",
                loraCommunicationStatus="CONNECTED",
                loraRssiDbm=-85,
                esp32Status="OK",
                schemaVersion=1,
            )
        )
    return samples


def sample_payload() -> dict[str, object]:
    return make_samples(1)[0].model_dump(mode="json", by_alias=True)


def _test_settings(model_dir: Path) -> Settings:
    return Settings(
        model_dir=model_dir,
        service_api_key="test-key",
        min_training_samples=24,
        min_training_days=5,
        holdout_fraction=0.2,
        n_estimators=64,
        random_state=13,
    )
