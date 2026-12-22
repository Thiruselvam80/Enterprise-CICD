# Backend API Service

Python FastAPI service that acts as the public API layer for the enterprise DevOps platform.

## Directory Structure

```text
backend-api/
+---app
|   +---__init__.py
|   +---config.py
|   +---logging_config.py
|   \---main.py
+---Dockerfile
+---requirements.txt
+---.dockerignore
\---README.md
```

## Endpoints

| Endpoint | Purpose |
| --- | --- |
| `/health` | Basic health endpoint. |
| `/ready` | Readiness endpoint with optional payment-service dependency check. |
| `/metrics` | Prometheus metrics endpoint. |
| `/api/v1/status` | Runtime configuration summary. |
| `/api/v1/orders` | Example order creation endpoint. |

## Environment Variables

| Variable | Default | Description |
| --- | --- | --- |
| `SERVICE_NAME` | `backend-api` | Service name used in logs and responses. |
| `ENVIRONMENT` | `local` | Runtime environment name. |
| `LOG_LEVEL` | `INFO` | Logging level. |
| `PORT` | `8000` | HTTP port. |
| `WORKERS` | `2` | Uvicorn worker count. |
| `PAYMENT_SERVICE_URL` | `http://payment-service:8001` | Payment service base URL. |
| `PAYMENT_SERVICE_REQUIRED` | `false` | Makes readiness/order flow fail if payment is unavailable. |
| `REQUEST_TIMEOUT_SECONDS` | `5` | Outbound HTTP timeout. |

## Docker Build

```bash
docker build -t enterprise/backend-api:local .
```

## Docker Run

```bash
docker run --rm -p 8000:8000 -e PORT=8000 enterprise/backend-api:local
```

