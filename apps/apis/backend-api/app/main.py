import logging
import time
from contextlib import asynccontextmanager
from decimal import Decimal
from uuid import uuid4

import httpx
from fastapi import FastAPI, HTTPException, Request, Response, status
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field

from .config import Settings
from .logging_config import configure_logging


settings = Settings()
configure_logging(settings.log_level)
logger = logging.getLogger(settings.service_name)

REQUEST_COUNT = Counter(
    "backend_api_http_requests_total",
    "Total HTTP requests handled by the backend API service.",
    ["method", "path", "status_code"],
)
REQUEST_LATENCY = Histogram(
    "backend_api_http_request_duration_seconds",
    "HTTP request latency for the backend API service.",
    ["method", "path"],
)


class OrderRequest(BaseModel):
    customer_id: str = Field(..., min_length=1)
    amount: Decimal = Field(..., gt=0)
    currency: str = Field(default="USD", min_length=3, max_length=3)


class OrderResponse(BaseModel):
    order_id: str
    status: str
    payment_status: str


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
    title="Backend API",
    description="Public backend API for the enterprise DevOps platform.",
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
    payment_status = "not-required"

    try:
        async with httpx.AsyncClient(timeout=settings.request_timeout_seconds) as client:
            response = await client.get(f"{settings.payment_service_url}/health")
            payment_status = "healthy" if response.is_success else "degraded"
    except httpx.HTTPError:
        payment_status = "unreachable"

    if settings.payment_service_required and payment_status != "healthy":
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail={"status": "not-ready", "payment_service": payment_status},
        )

    return {
        "status": "ready",
        "service": settings.service_name,
        "payment_service": payment_status,
    }


@app.get("/metrics")
async def metrics():
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/v1/status")
async def api_status():
    return {
        "service": settings.service_name,
        "environment": settings.environment,
        "payment_service_url": settings.payment_service_url,
    }


@app.post("/api/v1/orders", response_model=OrderResponse, status_code=status.HTTP_201_CREATED)
async def create_order(order: OrderRequest):
    payment_status = "skipped"

    try:
        async with httpx.AsyncClient(timeout=settings.request_timeout_seconds) as client:
            response = await client.post(
                f"{settings.payment_service_url}/api/v1/payments/authorize",
                headers={"X-Payment-Token": settings.payment_token} if settings.payment_token else {},
                json={
                    "customer_id": order.customer_id,
                    "amount": str(order.amount),
                    "currency": order.currency.upper(),
                },
            )
            if response.status_code in (401, 403):
                raise HTTPException(status_code=503, detail="payment service authentication failed")
            if response.is_success:
                payment_status = response.json().get("status", "authorized")
            else:
                payment_status = "declined"
    except httpx.HTTPError:
        if settings.payment_service_required:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="payment service unavailable",
            )

    return OrderResponse(
        order_id=str(uuid4()),
        status="created",
        payment_status=payment_status,
    )

