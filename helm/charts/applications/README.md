# Application Helm Charts

This directory contains one production Helm chart per microservice.

## Charts

| Chart | Service | Runtime | Default Exposure |
| --- | --- | --- | --- |
| `frontend/` | Frontend | Flask | External ingress enabled |
| `backend-api/` | Backend API | FastAPI | External ingress enabled |
| `payment-service/` | Payment Service | FastAPI | Internal service, ingress disabled by default |

## Common Chart Files

Each chart contains the same production file set:

| File | Purpose |
| --- | --- |
| `Chart.yaml` | Chart metadata and versioning. |
| `values.yaml` | Default production configuration. |
| `.helmignore` | Files excluded from packaged chart artifacts. |
| `templates/_helpers.tpl` | Shared naming and labeling helpers. |
| `templates/serviceaccount.yaml` | Dedicated service identity. |
| `templates/configmap.yaml` | Non-sensitive runtime configuration. |
| `templates/secret.yaml` | Optional Kubernetes Secret template, disabled by default. |
| `templates/deployment.yaml` | Production workload definition. |
| `templates/service.yaml` | Stable in-cluster service. |
| `templates/ingress.yaml` | External or internal ingress routing. |
| `templates/hpa.yaml` | Horizontal Pod Autoscaler. |
| `templates/NOTES.txt` | Helm release notes. |
| `README.md` | Chart-specific explanation and production notes. |

## Production Defaults

- Non-root workload execution.
- Read-only root filesystem.
- Dropped Linux capabilities.
- Service account token automount disabled.
- Liveness, readiness, and startup probes.
- CPU and memory requests/limits.
- HPA autoscaling enabled.
- Pod anti-affinity and topology spread defaults.
- Harbor image pull secret reference.
- Optional secrets, with real secret values expected from Vault or External Secrets.

