from __future__ import annotations

import argparse
import json
import sys
from dataclasses import replace
from pathlib import Path
from typing import Sequence

from .artifacts import ModelStore
from .config import get_settings
from .logging_config import configure_logging
from .training import load_jsonl, train_models


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="smartcollar-ml")
    commands = parser.add_subparsers(dest="command", required=True)

    train = commands.add_parser("train", help="Train unpromoted per-animal model candidates")
    train.add_argument("--input", type=Path, required=True, help="Backend-enriched JSONL telemetry export")
    train.add_argument("--origin", choices=("PHYSICAL", "SIMULATED"), required=True)
    train.add_argument("--models-dir", type=Path)

    evaluate = commands.add_parser("evaluate", help="Review a candidate's held-out evaluation report")
    _add_model_identity_arguments(evaluate)

    promote = commands.add_parser("promote", help="Explicitly activate a reviewed model candidate")
    _add_model_identity_arguments(promote)
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    parser = build_parser()
    arguments = parser.parse_args(argv)
    settings = get_settings()
    configure_logging(settings.log_level)
    if getattr(arguments, "models_dir", None) is not None:
        settings = replace(settings, model_dir=arguments.models_dir)

    try:
        if arguments.command == "train":
            samples = load_jsonl(arguments.input)
            summaries = train_models(
                samples,
                arguments.origin,
                ModelStore(settings.model_dir),
                settings,
            )
            print(json.dumps([summary.as_json() for summary in summaries], indent=2, sort_keys=True))
            return 0

        store = ModelStore(settings.model_dir)
        if arguments.command == "evaluate":
            metadata = store.candidate_metadata(
                arguments.farm_id,
                arguments.animal_id,
                arguments.origin,
                arguments.model_version,
            )
            print(json.dumps(metadata["evaluation"], indent=2, sort_keys=True))
            return 0

        store.promote(
            arguments.farm_id,
            arguments.animal_id,
            arguments.origin,
            arguments.model_version,
        )
        print(json.dumps({"promotedModelVersion": arguments.model_version}, sort_keys=True))
        return 0
    except (OSError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2


def _add_model_identity_arguments(parser: argparse.ArgumentParser) -> None:
    parser.add_argument("--farm-id", type=int, required=True)
    parser.add_argument("--animal-id", type=int, required=True)
    parser.add_argument("--origin", choices=("PHYSICAL", "SIMULATED"), required=True)
    parser.add_argument("--model-version", required=True)
    parser.add_argument("--models-dir", type=Path)
