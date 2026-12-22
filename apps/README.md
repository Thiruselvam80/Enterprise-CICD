# Application Services

This directory contains the first three production-oriented microservices for the enterprise DevOps platform.

## Service Layout

```text
apps/
+---web
|   \---frontend
+---apis
|   \---backend-api
\---services
    \---payment-service
```

## Services

| Service | Runtime | Purpose | Default Port |
| --- | --- | --- | --- |
| `web/frontend` | Python Flask | User-facing frontend and platform status page. | `5000` |
| `apis/backend-api` | Python FastAPI | Public API layer and order orchestration. | `8000` |
| `services/payment-service` | Python FastAPI | Payment authorization domain service. | `8001` |

## Common Production Features

- Dockerfile per service.
- Non-root container user.
- Configurable ports through environment variables.
- `/health` endpoint.
- `/metrics` Prometheus endpoint.
- Structured JSON logging to stdout.
- Service-specific README and runtime configuration.

Kubernetes manifests are intentionally not included in this layer.

