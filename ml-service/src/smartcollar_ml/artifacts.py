from __future__ import annotations

import json
import os
import re
import tempfile
from pathlib import Path
from typing import Any

import joblib

from .schemas import DataOrigin

MODEL_VERSION_PATTERN = re.compile(r"^if-v1-[0-9a-f]{16}$")


class ActiveModelNotFoundError(FileNotFoundError):
    pass


class ModelStore:
    def __init__(self, root: Path) -> None:
        self.root = Path(root)

    def save_candidate(
        self,
        farm_id: int,
        animal_id: int,
        origin: DataOrigin,
        model_version: str,
        estimator: Any,
        encoder: Any,
        metadata: dict[str, Any],
    ) -> None:
        directory = self._directory(farm_id, animal_id, origin)
        directory.mkdir(parents=True, exist_ok=True)
        self._atomic_joblib(
            directory / f"{model_version}.joblib",
            {"estimator": estimator, "encoder": encoder},
        )
        self._atomic_json(directory / f"{model_version}.json", metadata)

    def promote(
        self,
        farm_id: int,
        animal_id: int,
        origin: DataOrigin,
        model_version: str,
    ) -> None:
        metadata = self.candidate_metadata(farm_id, animal_id, origin, model_version)
        if metadata.get("evaluation", {}).get("method") != "chronological_holdout":
            raise ValueError("Only candidates with a completed chronological holdout evaluation can be promoted")
        self._atomic_json(
            self._directory(farm_id, animal_id, origin) / "current.json",
            {"modelVersion": model_version},
        )

    def candidate_metadata(
        self,
        farm_id: int,
        animal_id: int,
        origin: DataOrigin,
        model_version: str,
    ) -> dict[str, Any]:
        self._validate_model_version(model_version)
        metadata_path = self._directory(farm_id, animal_id, origin) / f"{model_version}.json"
        with metadata_path.open(encoding="utf-8") as file:
            metadata = json.load(file)
        if not (metadata_path.parent / f"{model_version}.joblib").is_file():
            raise ActiveModelNotFoundError("Candidate model artifact is missing")
        return metadata

    def load_active(
        self,
        farm_id: int,
        animal_id: int,
        origin: DataOrigin,
    ) -> tuple[Any, Any, dict[str, Any]]:
        directory = self._directory(farm_id, animal_id, origin)
        pointer = directory / "current.json"
        if not pointer.is_file():
            raise ActiveModelNotFoundError("No model has been promoted for this animal and origin")
        with pointer.open(encoding="utf-8") as file:
            model_version = json.load(file).get("modelVersion")
        if not isinstance(model_version, str) or not MODEL_VERSION_PATTERN.fullmatch(model_version):
            raise ValueError("Active model pointer contains an invalid version")
        metadata = self.candidate_metadata(farm_id, animal_id, origin, model_version)
        with (directory / f"{model_version}.joblib").open("rb") as file:
            artifact = joblib.load(file)
        if metadata.get("farmId") != farm_id or metadata.get("animalId") != animal_id:
            raise ValueError("Model metadata does not match its storage identity")
        if metadata.get("trainingDataOrigin") != origin:
            raise ValueError("Model provenance does not match its storage identity")
        return artifact["estimator"], artifact["encoder"], metadata

    def _directory(self, farm_id: int, animal_id: int, origin: DataOrigin) -> Path:
        if farm_id <= 0 or animal_id <= 0:
            raise ValueError("Farm and animal identifiers must be positive")
        if origin not in {"PHYSICAL", "SIMULATED"}:
            raise ValueError("Unsupported telemetry origin")
        return self.root / str(farm_id) / str(animal_id) / origin

    @staticmethod
    def _validate_model_version(model_version: str) -> None:
        if not MODEL_VERSION_PATTERN.fullmatch(model_version):
            raise ValueError("Invalid model version")

    @staticmethod
    def _atomic_joblib(path: Path, artifact: Any) -> None:
        temporary_path: Path | None = None
        try:
            with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
                temporary_path = Path(file.name)
                joblib.dump(artifact, file)
            os.replace(temporary_path, path)
        finally:
            if temporary_path is not None and temporary_path.exists():
                temporary_path.unlink()

    @staticmethod
    def _atomic_json(path: Path, value: dict[str, Any]) -> None:
        temporary_path: Path | None = None
        try:
            with tempfile.NamedTemporaryFile(
                mode="w",
                encoding="utf-8",
                dir=path.parent,
                delete=False,
            ) as file:
                temporary_path = Path(file.name)
                json.dump(value, file, sort_keys=True, separators=(",", ":"))
                file.flush()
                os.fsync(file.fileno())
            os.replace(temporary_path, path)
        finally:
            if temporary_path is not None and temporary_path.exists():
                temporary_path.unlink()
