from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Settings:
    model_dir: Path = Path(os.getenv("ML_MODEL_DIR", "models"))
    service_api_key: str | None = os.getenv("ML_SERVICE_API_KEY") or None
    min_training_samples: int = int(os.getenv("ML_MIN_TRAINING_SAMPLES", "64"))
    min_training_days: int = int(os.getenv("ML_MIN_TRAINING_DAYS", "7"))
    holdout_fraction: float = float(os.getenv("ML_HOLDOUT_FRACTION", "0.2"))
    n_estimators: int = int(os.getenv("ML_N_ESTIMATORS", "200"))
    random_state: int = int(os.getenv("ML_RANDOM_STATE", "42"))
    log_level: str = os.getenv("ML_LOG_LEVEL", "INFO")

    def __post_init__(self) -> None:
        if self.min_training_samples < 4:
            raise ValueError("ML_MIN_TRAINING_SAMPLES must be at least 4")
        if self.min_training_days < 1:
            raise ValueError("ML_MIN_TRAINING_DAYS must be at least 1")
        if not 0.05 <= self.holdout_fraction <= 0.5:
            raise ValueError("ML_HOLDOUT_FRACTION must be between 0.05 and 0.5")
        if self.n_estimators < 50:
            raise ValueError("ML_N_ESTIMATORS must be at least 50")
        if not self.log_level.upper() in {"DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"}:
            raise ValueError("ML_LOG_LEVEL is not a supported logging level")


def get_settings() -> Settings:
    return Settings()
