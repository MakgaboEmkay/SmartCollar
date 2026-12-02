from __future__ import annotations

import math
from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator

DataOrigin = Literal["PHYSICAL", "SIMULATED"]
MovementState = Literal["RESTING", "WALKING", "ACTIVE", "UNKNOWN"]
GpsFixStatus = Literal["NO_FIX", "FIX_2D", "FIX_3D", "UNKNOWN"]


class TelemetrySample(BaseModel):
    model_config = ConfigDict(
        populate_by_name=True,
        extra="forbid",
        allow_inf_nan=False,
    )

    farm_id: int = Field(alias="farmId", gt=0)
    animal_id: int = Field(alias="animalId", gt=0)
    collar_id: int = Field(alias="collarId", gt=0)
    assignment_id: int = Field(alias="assignmentId", gt=0)
    event_uuid: UUID = Field(alias="eventUuid")
    measured_at: datetime = Field(alias="measuredAt")
    received_at: datetime | None = Field(default=None, alias="receivedAt")
    data_origin: DataOrigin = Field(alias="dataOrigin")

    gps_latitude: float | None = Field(default=None, alias="gpsLatitude", ge=-90, le=90)
    gps_longitude: float | None = Field(default=None, alias="gpsLongitude", ge=-180, le=180)
    gps_fix_status: GpsFixStatus | None = Field(default=None, alias="gpsFixStatus")
    activity_percent: float | None = Field(default=None, alias="activityPercent", ge=0, le=100)
    movement_state: MovementState | None = Field(default=None, alias="movementState")
    temperature_c: float | None = Field(default=None, alias="temperatureC", ge=-999.99, le=999.99)

    # These are accepted to preserve the backend telemetry contract, but are not
    # animal-behaviour features; device health must not masquerade as animal risk.
    battery_percent: float | None = Field(default=None, alias="batteryPercent", ge=0, le=100)
    battery_condition: str | None = Field(default=None, alias="batteryCondition")
    lora_communication_status: str | None = Field(default=None, alias="loraCommunicationStatus")
    lora_rssi_dbm: int | None = Field(default=None, alias="loraRssiDbm", ge=-200, le=0)
    esp32_status: str | None = Field(default=None, alias="esp32Status")
    schema_version: int | None = Field(default=None, alias="schemaVersion", gt=0)

    @model_validator(mode="after")
    def validate_measurement_context(self) -> TelemetrySample:
        for name, value in (("measuredAt", self.measured_at), ("receivedAt", self.received_at)):
            if value is not None and (value.tzinfo is None or value.utcoffset() is None):
                raise ValueError(f"{name} must include a timezone")
        has_latitude = self.gps_latitude is not None
        has_longitude = self.gps_longitude is not None
        if has_latitude != has_longitude:
            raise ValueError("gpsLatitude and gpsLongitude must be provided together")
        if self.gps_fix_status in {"FIX_2D", "FIX_3D"} and not has_latitude:
            raise ValueError("GPS coordinates are required when a fix is reported")
        if self.gps_fix_status == "NO_FIX" and has_latitude:
            raise ValueError("GPS coordinates must be omitted when gpsFixStatus is NO_FIX")
        return self

    def has_behavioral_observation(self) -> bool:
        return any(
            (
                self.activity_percent is not None,
                self.temperature_c is not None,
                self.has_gps_fix(),
                self.movement_state not in {None, "UNKNOWN"},
            )
        )

    def has_gps_fix(self) -> bool:
        return (
            self.gps_latitude is not None
            and self.gps_longitude is not None
            and self.gps_fix_status in {"FIX_2D", "FIX_3D"}
            and math.isfinite(self.gps_latitude)
            and math.isfinite(self.gps_longitude)
        )


class InferenceRequest(BaseModel):
    model_config = ConfigDict(populate_by_name=True, extra="forbid")

    observation: TelemetrySample


class FeatureDeviation(BaseModel):
    feature: str
    unit: str | None = None
    observed_value: float | str | None = Field(default=None, alias="observedValue")
    training_median: float | None = Field(default=None, alias="trainingMedian")
    difference_from_median: float | None = Field(default=None, alias="differenceFromMedian")
    robust_z_score: float | None = Field(default=None, alias="robustZScore")
    missing: bool = False
    training_missing_rate: float | None = Field(default=None, alias="trainingMissingRate")
    training_frequency: float | None = Field(default=None, alias="trainingFrequency")
    unseen_category: bool = Field(default=False, alias="unseenCategory")


class UncertaintyInfo(BaseModel):
    calibrated_probability: bool = Field(default=False, alias="calibratedProbability")
    message: str
    training_sample_count: int = Field(alias="trainingSampleCount")


class DataProvenance(BaseModel):
    observed_data_origin: DataOrigin = Field(alias="observedDataOrigin")
    training_data_origin: DataOrigin = Field(alias="trainingDataOrigin")
    training_dataset_version: str = Field(alias="trainingDatasetVersion")
    measured_at: datetime = Field(alias="measuredAt")
    received_at: datetime | None = Field(alias="receivedAt")
    assignment_id: int = Field(alias="assignmentId")
    collar_id: int = Field(alias="collarId")
    is_simulated: bool = Field(alias="isSimulated")


class InferenceResponse(BaseModel):
    animal_id: int = Field(alias="animalId")
    farm_id: int = Field(alias="farmId")
    collar_id: int = Field(alias="collarId")
    assignment_id: int = Field(alias="assignmentId")
    event_uuid: UUID = Field(alias="eventUuid")
    model_version: str = Field(alias="modelVersion")
    model_trained_at: datetime = Field(alias="modelTrainedAt")
    training_period_start: datetime = Field(alias="trainingPeriodStart")
    training_period_end: datetime = Field(alias="trainingPeriodEnd")
    anomaly_score: float = Field(alias="anomalyScore")
    risk_category: Literal["ANOMALOUS_PATTERN", "NO_ANOMALY_FLAG"] = Field(alias="riskCategory")
    feature_deviations: list[FeatureDeviation] = Field(alias="featureDeviations")
    explanation: str
    uncertainty: UncertaintyInfo
    provenance: DataProvenance


class HealthResponse(BaseModel):
    status: Literal["ok"] = "ok"
    service: Literal["smartcollar-ml"] = "smartcollar-ml"
