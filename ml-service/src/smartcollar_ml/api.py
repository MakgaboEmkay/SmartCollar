from __future__ import annotations

import hmac
import logging

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from .artifacts import ActiveModelNotFoundError, ModelStore
from .config import Settings, get_settings
from .inference import NoBehavioralFeaturesError, infer
from .logging_config import configure_logging
from .schemas import HealthResponse, InferenceRequest, InferenceResponse

logger = logging.getLogger("smartcollar_ml.api")


def create_app(settings: Settings | None = None) -> FastAPI:
    app_settings = settings or get_settings()
    store = ModelStore(app_settings.model_dir)
    configure_logging(app_settings.log_level)
    app = FastAPI(
        title="SmartCollar ML Service",
        version="0.1.0",
        docs_url=None,
        redoc_url=None,
        openapi_url=None,
    )

    def require_backend_service(
        service_key: str | None = Header(default=None, alias="X-ML-Service-Key"),
    ) -> None:
        expected = app_settings.service_api_key
        if not expected:
            raise HTTPException(
                status_code=503,
                detail="Service-to-service authentication is not configured",
            )
        if service_key is None or not hmac.compare_digest(service_key, expected):
            raise HTTPException(status_code=401, detail="Invalid service credentials")

    @app.exception_handler(RequestValidationError)
    async def validation_error_handler(
        _request: Request,
        error: RequestValidationError,
    ) -> JSONResponse:
        errors = [
            {"location": list(item["loc"]), "message": item["msg"], "type": item["type"]}
            for item in error.errors()
        ]
        return JSONResponse(status_code=422, content={"detail": "Request validation failed", "errors": errors})

    @app.get("/healthz", response_model=HealthResponse)
    def health() -> HealthResponse:
        return HealthResponse()

    @app.post(
        "/v1/inference",
        response_model=InferenceResponse,
        dependencies=[Depends(require_backend_service)],
    )
    def inference(request: InferenceRequest) -> InferenceResponse:
        try:
            result = infer(request.observation, store)
        except ActiveModelNotFoundError as error:
            raise HTTPException(
                status_code=503,
                detail="No promoted model is available for this animal and telemetry origin",
            ) from error
        except NoBehavioralFeaturesError as error:
            raise HTTPException(status_code=422, detail=str(error)) from error
        logger.info(
            "inference_completed",
            extra={
                "event": "inference_completed",
                "model_version": result.model_version,
                "anomalous": result.risk_category == "ANOMALOUS_PATTERN",
            },
        )
        return result

    return app


app = create_app()
