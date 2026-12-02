# SmartCollar ML service

This service trains individual-animal Isolation Forest models from backend-enriched telemetry history. It is an experimental, non-diagnostic anomaly indicator. It does not detect or diagnose heartwater, other diseases, or predator attacks.

## Current readiness

- The repository did not contain a telemetry dataset or existing ML implementation when this service was added.
- Tests train real scikit-learn estimators on explicitly synthetic, temporary fixtures. Those fixtures are test-only and are not evidence of livestock accuracy.
- No trained model is committed, promoted, or considered operational. Inference returns `503` until an evaluated candidate is explicitly promoted.
- Spring Boot is not connected to this service in this phase. The proposed boundary and exact data mapping are in [docs/backend-integration.md](docs/backend-integration.md).

## Environment and tests

Python 3.14.6 was available in the development environment. The service uses an isolated virtual environment and declares FastAPI, scikit-learn, NumPy, Joblib, Uvicorn, pytest and HTTPX dependencies in `pyproject.toml`.

From `ml-service` on Windows:

```powershell
py -3.14 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -e ".[dev]"
.\.venv\Scripts\python.exe -m pytest
```

The `.venv`, local environment files, model artifacts and test caches are ignored by Git.

## Training, evaluation and promotion

Training input is newline-delimited JSON. Each line is one persisted telemetry reading enriched by Spring Boot with the reading's **historical** farm, animal, collar and assignment identity. See the backend contract for flattening the existing paginated telemetry response. The origin must come from the backend response; never infer or override it from Unity/client input.

```powershell
$env:ML_MIN_TRAINING_SAMPLES = "64"
$env:ML_MIN_TRAINING_DAYS = "7"
.\.venv\Scripts\python.exe -m smartcollar_ml train `
  --input .\data\physical-history.jsonl `
  --origin PHYSICAL
```

Training creates a versioned **candidate**, not an active model. Each farm/animal/origin gets a separate artifact. The trainer filters to the requested origin, rejects repeated collar/event UUIDs, sorts by measurement time, reserves the newest fraction as a chronological holdout, and requires the fit partition to meet the configured sample and UTC-day minimums. A held-out report records the predicted flagged fraction and anomaly-score distribution. Without verified labels, it intentionally reports no accuracy, precision, recall or calibrated probability.

Review the candidate evaluation before activating it:

```powershell
.\.venv\Scripts\python.exe -m smartcollar_ml evaluate `
  --farm-id 12 --animal-id 34 --origin PHYSICAL `
  --model-version if-v1-0123456789abcdef

.\.venv\Scripts\python.exe -m smartcollar_ml promote `
  --farm-id 12 --animal-id 34 --origin PHYSICAL `
  --model-version if-v1-0123456789abcdef
```

Promotion writes an atomic active-version pointer. Earlier artifacts remain available for rollback by promoting an earlier candidate. Model files are trusted local artifacts; do not load artifacts supplied by users or untrusted systems.

### Feature handling

The behavioral model uses activity, temperature, valid-fix GPS displacement from that animal's training GPS center, movement state and UTC time-of-day. Battery, LoRa and ESP32 fields are accepted for contract compatibility but excluded from animal-behavior scoring; device faults should not be represented as animal health risk.

Unavailable sensor values stay null in the request and response evidence. For matrix construction only, missing numeric values use the training-set median and get an explicit missingness indicator. The original observation is not changed, and the response exposes missingness and the training missing rate. GPS contributes only when both coordinates and a `FIX_2D`/`FIX_3D` status are present. No GPS displacement is calculated from missing or no-fix positions.

Anomaly categories come from the fitted Isolation Forest's prediction. Feature evidence reports observed values relative to that animal's training median/MAD; this is descriptive context, not a feature-attribution score or a separate alert threshold. The returned Isolation Forest score is not a probability.

## Running the API

Configure `ML_MODEL_DIR` and `ML_SERVICE_API_KEY` through the deployment secret/configuration system; do not commit a key. The health endpoint is a liveness check only. Inference requires the backend service key and an explicitly promoted model.

```powershell
$env:ML_MODEL_DIR = ".\models"
$env:ML_SERVICE_API_KEY = "<set-through-a-secret-manager>"
.\.venv\Scripts\python.exe -m uvicorn smartcollar_ml.api:app --host 127.0.0.1 --port 8081
```

`GET /healthz` returns service liveness. `POST /v1/inference` accepts one backend-authorized observation in the shape documented in [docs/backend-integration.md](docs/backend-integration.md). The ML service has no database access and does not create detections, alerts, acknowledgements or SmartResponse notifications.

## Learning from verified outcomes

The feedback and model-governance proposal is in [docs/model-development-and-feedback.md](docs/model-development-and-feedback.md). This phase does not implement a feedback endpoint or automatic retraining. Farmer/veterinary outcomes must not enter supervised training until their provenance and verification status are recorded and the resulting model passes a separate evaluation and promotion review.
