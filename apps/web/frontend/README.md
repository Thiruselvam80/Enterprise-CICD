# Frontend Service

Python Flask frontend for the enterprise DevOps platform.

## Directory Structure

```text
frontend/
+---app
|   +---templates
|   |   \---index.html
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
| `/` | Basic platform status page. |
| `/health` | Health endpoint for load balancers and container health checks. |
| `/metrics` | Prometheus metrics endpoint. |

## Environment Variables

| Variable | Default | Description |
| --- | --- | --- |
| `SERVICE_NAME` | `frontend` | Service name used in logs and responses. |
| `ENVIRONMENT` | `local` | Runtime environment name. |
| `LOG_LEVEL` | `INFO` | Logging level. |
| `BACKEND_API_URL` | `http://backend-api:8000` | Backend API base URL. |
| `PORT` | `5000` | HTTP port. |
| `WEB_CONCURRENCY` | `2` | Gunicorn worker count. |
| `WEB_THREADS` | `4` | Gunicorn threads per worker. |
| `GUNICORN_TIMEOUT` | `30` | Gunicorn request timeout in seconds. |

## Docker Build

```bash
docker build -t enterprise/frontend:local .
```

## Docker Run

```bash
docker run --rm -p 5000:5000 -e PORT=5000 enterprise/frontend:local
```

