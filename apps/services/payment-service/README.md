# Payment Service

Python FastAPI service responsible for payment authorization.

The current implementation uses a configurable mock provider. This keeps the service safe for local and CI environments while preserving the boundary where a real payment provider adapter can be introduced.

## Directory Structure

```text
payment-service/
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
| `/ready` | Readiness endpoint with provider status. |
| `/metrics` | Prometheus metrics endpoint. |
| `/api/v1/payments/authorize` | Payment authorization endpoint. |

## Environment Variables

| Variable | Default | Description |
| --- | --- | --- |
| `SERVICE_NAME` | `payment-service` | Service name used in logs and responses. |
| `ENVIRONMENT` | `local` | Runtime environment name. |
| `LOG_LEVEL` | `INFO` | Logging level. |
| `PORT` | `8001` | HTTP port. |
| `WORKERS` | `2` | Uvicorn worker count. |
| `PAYMENT_PROVIDER` | `mock` | Active payment provider adapter. |
| `DEFAULT_CURRENCY` | `USD` | Default currency for requests. |
| `MAX_AUTHORIZATION_AMOUNT` | `10000.00` | Maximum amount approved by the mock provider. |

## Docker Build

```bash
docker build -t enterprise/payment-service:local .
```

## Docker Run

```bash
docker run --rm -p 8001:8001 -e PORT=8001 enterprise/payment-service:local
```

