import logging
import time

import requests
from flask import Flask, Response, jsonify, render_template, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from .config import Settings
from .logging_config import configure_logging


REQUEST_COUNT = Counter(
    "frontend_http_requests_total",
    "Total HTTP requests handled by the frontend service.",
    ["method", "endpoint", "status_code"],
)
REQUEST_LATENCY = Histogram(
    "frontend_http_request_duration_seconds",
    "HTTP request latency for the frontend service.",
    ["method", "endpoint"],
)


def create_app() -> Flask:
    settings = Settings()
    configure_logging(settings.log_level)

    app = Flask(__name__)
    app.config["SETTINGS"] = settings

    logger = logging.getLogger(settings.service_name)

    @app.before_request
    def before_request() -> None:
        request.start_time = time.perf_counter()

    @app.after_request
    def after_request(response):
        endpoint = request.endpoint or "unknown"
        duration = time.perf_counter() - request.start_time
        REQUEST_COUNT.labels(request.method, endpoint, response.status_code).inc()
        REQUEST_LATENCY.labels(request.method, endpoint).observe(duration)
        logger.info(
            "request completed",
            extra={
                "service": settings.service_name,
                "environment": settings.environment,
                "method": request.method,
                "path": request.path,
                "status_code": response.status_code,
                "duration_ms": round(duration * 1000, 2),
            },
        )
        return response

    @app.get("/")
    def index():
        backend_status = "unavailable"
        try:
            response = requests.get(f"{settings.backend_api_url}/health", timeout=2)
            backend_status = "healthy" if response.ok else "degraded"
        except requests.RequestException:
            backend_status = "unreachable"

        return render_template(
            "index.html",
            service_name=settings.service_name,
            environment=settings.environment,
            backend_api_url=settings.backend_api_url,
            backend_status=backend_status,
        )

    @app.get("/health")
    def health():
        return jsonify(
            {
                "status": "healthy",
                "service": settings.service_name,
                "environment": settings.environment,
            }
        )

    @app.get("/metrics")
    def metrics():
        return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

    return app


if __name__ == "__main__":
    app = create_app()
    settings = app.config["SETTINGS"]
    app.run(host="0.0.0.0", port=settings.port)

