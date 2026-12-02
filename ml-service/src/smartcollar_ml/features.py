from __future__ import annotations

import math
from dataclasses import dataclass
from datetime import timezone
from typing import Any

import numpy as np

from .schemas import FeatureDeviation, TelemetrySample

NUMERIC_CANDIDATES = ("activity_percent", "temperature_c", "gps_displacement_m")
FEATURE_UNITS = {
    "activity_percent": "%",
    "temperature_c": "°C",
    "gps_displacement_m": "m",
}
FEATURE_API_NAMES = {
    "activity_percent": "activityPercent",
    "temperature_c": "temperatureC",
    "gps_displacement_m": "gpsDisplacement",
}


@dataclass(frozen=True)
class FeatureEncoder:
    numeric_features: tuple[str, ...]
    medians: dict[str, float]
    median_absolute_deviations: dict[str, float]
    missing_rates: dict[str, float]
    gps_center: tuple[float, float] | None
    movement_categories: tuple[str, ...]
    movement_frequencies: dict[str, float]
    movement_missing_rate: float

    @classmethod
    def fit(cls, samples: list[TelemetrySample]) -> FeatureEncoder:
        gps_fixes = [sample for sample in samples if sample.has_gps_fix()]
        gps_center = None
        if gps_fixes:
            gps_center = (
                float(np.median([sample.gps_latitude for sample in gps_fixes])),
                float(np.median([sample.gps_longitude for sample in gps_fixes])),
            )

        values = [cls._numeric_values(sample, gps_center) for sample in samples]
        numeric_features = tuple(
            name for name in NUMERIC_CANDIDATES
            if any(row[name] is not None for row in values)
        )
        medians: dict[str, float] = {}
        deviations: dict[str, float] = {}
        missing_rates: dict[str, float] = {}
        for name in numeric_features:
            observed = np.asarray(
                [row[name] for row in values if row[name] is not None],
                dtype=np.float64,
            )
            median = float(np.median(observed))
            medians[name] = median
            deviations[name] = float(np.median(np.abs(observed - median)))
            missing_rates[name] = 1.0 - len(observed) / len(samples)

        states = [cls._known_movement_state(sample) for sample in samples]
        movement_categories = tuple(sorted({state for state in states if state is not None}))
        movement_frequencies = {
            state: states.count(state) / len(samples)
            for state in movement_categories
        }
        movement_missing_rate = sum(state is None for state in states) / len(samples)
        return cls(
            numeric_features=numeric_features,
            medians=medians,
            median_absolute_deviations=deviations,
            missing_rates=missing_rates,
            gps_center=gps_center,
            movement_categories=movement_categories,
            movement_frequencies=movement_frequencies,
            movement_missing_rate=movement_missing_rate,
        )

    @staticmethod
    def _known_movement_state(sample: TelemetrySample) -> str | None:
        if sample.movement_state in {None, "UNKNOWN"}:
            return None
        return sample.movement_state

    @staticmethod
    def _numeric_values(
        sample: TelemetrySample,
        gps_center: tuple[float, float] | None,
    ) -> dict[str, float | None]:
        displacement = None
        if gps_center is not None and sample.has_gps_fix():
            displacement = _distance_meters(
                sample.gps_latitude,
                sample.gps_longitude,
                gps_center[0],
                gps_center[1],
            )
        return {
            "activity_percent": sample.activity_percent,
            "temperature_c": sample.temperature_c,
            "gps_displacement_m": displacement,
        }

    def transform(self, samples: list[TelemetrySample]) -> np.ndarray:
        rows: list[list[float]] = []
        for sample in samples:
            numeric = self._numeric_values(sample, self.gps_center)
            row: list[float] = []
            for name in self.numeric_features:
                value = numeric[name]
                row.extend(
                    (
                        self.medians[name] if value is None else value,
                        float(value is None),
                    )
                )
            movement_state = self._known_movement_state(sample)
            row.extend(float(movement_state == category) for category in self.movement_categories)
            row.append(float(movement_state is None))
            hour = sample.measured_at.astimezone(timezone.utc)
            hour_of_day = hour.hour + hour.minute / 60 + hour.second / 3600
            angle = 2 * math.pi * hour_of_day / 24
            row.extend((math.sin(angle), math.cos(angle)))
            rows.append(row)
        return np.asarray(rows, dtype=np.float64)

    def explain(self, sample: TelemetrySample) -> list[FeatureDeviation]:
        numeric = self._numeric_values(sample, self.gps_center)
        evidence: list[FeatureDeviation] = []
        for name in self.numeric_features:
            observed = numeric[name]
            median = self.medians[name]
            difference = None if observed is None else observed - median
            mad = self.median_absolute_deviations[name]
            robust_z = None
            if difference is not None and mad > 0:
                robust_z = 0.6745 * difference / mad
            evidence.append(
                FeatureDeviation(
                    feature=FEATURE_API_NAMES[name],
                    unit=FEATURE_UNITS[name],
                    observedValue=observed,
                    trainingMedian=median,
                    differenceFromMedian=difference,
                    robustZScore=robust_z,
                    missing=observed is None,
                    trainingMissingRate=self.missing_rates[name],
                )
            )

        state = self._known_movement_state(sample)
        if self.movement_categories:
            frequency = self.movement_frequencies.get(state) if state is not None else None
            evidence.append(
                FeatureDeviation(
                    feature="movementState",
                    unit="state",
                    observedValue=state,
                    missing=state is None,
                    trainingMissingRate=self.movement_missing_rate,
                    trainingFrequency=frequency,
                    unseenCategory=state is not None and frequency is None,
                )
            )
        return evidence

    def schema(self) -> dict[str, Any]:
        columns: list[str] = []
        for name in self.numeric_features:
            columns.extend((name, f"{name}__missing"))
        columns.extend(f"movement_state_{state}" for state in self.movement_categories)
        columns.extend(("movement_state__missing", "hour_sin", "hour_cos"))
        return {
            "version": 1,
            "modelColumns": columns,
            "numericFeatures": list(self.numeric_features),
            "movementCategories": list(self.movement_categories),
            "timestampFeatures": ["hour_sin", "hour_cos"],
            "gpsPolicy": "Use distance from the per-animal training GPS median only for FIX_2D/FIX_3D readings.",
            "missingValuePolicy": (
                "Numeric nulls use a median calculated from this animal's training rows inside "
                "the model matrix and get a missingness indicator; source values remain null."
            ),
        }


def _distance_meters(latitude: float, longitude: float, center_latitude: float, center_longitude: float) -> float:
    earth_radius_meters = 6_371_000.0
    lat1 = math.radians(latitude)
    lat2 = math.radians(center_latitude)
    delta_lat = lat2 - lat1
    delta_lon = math.radians(center_longitude - longitude)
    haversine = (
        math.sin(delta_lat / 2) ** 2
        + math.cos(lat1) * math.cos(lat2) * math.sin(delta_lon / 2) ** 2
    )
    return 2 * earth_radius_meters * math.asin(min(1.0, math.sqrt(haversine)))
