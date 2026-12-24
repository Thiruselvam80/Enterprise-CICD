import logging
import secrets
import time
from contextlib import asynccontextmanager
from decimal import Decimal
from uuid import uuid4

from fastapi import FastAPI, HTTPException, Request, Response, status
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field

from .config import Settings
from .logging_config import configure_logging


settings = Settings()
configure_logging(settings.log_level)
logger = logging.getLogger(settings.service_name)

REQUEST_COUNT = Counter(
    "payment_service_http_requests_total",
    "Total HTTP requests handled by the payment service.",
    ["method", "path", "status_code"],
)
REQUEST_LATENCY = Histogram(
    "payment_service_http_request_duration_seconds",
    "HTTP request latency for the payment service.",
    ["method", "path"],
)
PAYMENT_AUTHORIZATIONS = Counter(
    "payment_service_authorizations_total",
    "Total payment authorization attempts.",
    ["status", "currency"],
)


class PaymentAuthorizationRequest(BaseModel):
    customer_id: str = Field(..., min_length=1)
    amount: Decimal = Field(..., gt=0)
    currency: str = Field(default_factory=lambda: settings.default_currency, min_length=3, max_length=3)
    idempotency_key: str | None = Field(default=None, min_length=8, max_length=128)


class PaymentAuthorizationResponse(BaseModel):
    payment_id: str
    status: str
    provider: str
    amount: str
    currency: str


@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info(
        "service starting",
        extra={"service": settings.service_name, "environment": settings.environment},
    )
    yield
    logger.info(
        "service stopping",
        extra={"service": settings.service_name, "environment": settings.environment},
    )


app = FastAPI(
    title="Payment Service",
    description="Payment authorization service for the enterprise DevOps platform.",
    version="1.0.0",
    lifespan=lifespan,
)


@app.middleware("http")
async def metrics_and_logging_middleware(request: Request, call_next):
    start_time = time.perf_counter()
    status_code = status.HTTP_500_INTERNAL_SERVER_ERROR

    try:
        response = await call_next(request)
        status_code = response.status_code
        return response
    except Exception:
        logger.exception(
            "request failed",
            extra={
                "service": settings.service_name,
                "environment": settings.environment,
                "method": request.method,
                "path": request.url.path,
                "status_code": status_code,
            },
        )
        raise
    finally:
        duration = time.perf_counter() - start_time
        # Do not create a metric series for every unmatched URL.
        path = getattr(request.scope.get("route"), "path", "unmatched")
        REQUEST_COUNT.labels(request.method, path, status_code).inc()
        REQUEST_LATENCY.labels(request.method, path).observe(duration)
        logger.info(
            "request completed",
            extra={
                "service": settings.service_name,
                "environment": settings.environment,
                "method": request.method,
                "path": request.url.path,
                "status_code": status_code,
                "duration_ms": round(duration * 1000, 2),
            },
        )


@app.get("/health")
async def health():
    return {
        "status": "healthy",
        "service": settings.service_name,
        "environment": settings.environment,
    }


@app.get("/ready")
async def ready():
    return {
        "status": "ready",
        "service": settings.service_name,
        "provider": settings.payment_provider,
    }


@app.get("/metrics")
async def metrics():
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.post(
    "/api/v1/payments/authorize",
    response_model=PaymentAuthorizationResponse,
    status_code=status.HTTP_201_CREATED,
)
async def authorize_payment(payment: PaymentAuthorizationRequest, request: Request):
    if settings.payment_token and not secrets.compare_digest(
        request.headers.get("X-Payment-Token", "").encode(), settings.payment_token.encode()
    ):
        raise HTTPException(status_code=401, detail="authentication required")
    currency = payment.currency.upper()
    payment_id = str(uuid4())

    if payment.amount > settings.max_authorization_amount:
        payment_status = "declined"
    else:
        payment_status = "authorized"

    PAYMENT_AUTHORIZATIONS.labels(payment_status, currency).inc()
    logger.info(
        "payment authorization completed",
        extra={
            "service": settings.service_name,
            "environment": settings.environment,
            "payment_id": payment_id,
            "payment_status": payment_status,
            "amount": str(payment.amount),
            "currency": currency,
        },
    )

    return PaymentAuthorizationResponse(
        payment_id=payment_id,
        status=payment_status,
        provider=settings.payment_provider,
        amount=str(payment.amount),
        currency=currency,
    )

