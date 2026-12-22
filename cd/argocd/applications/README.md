# ArgoCD Applications

This folder contains ArgoCD `Application` manifests for service deployments.

## Production Applications

| File | Purpose |
| --- | --- |
| `prod/payment-service.yaml` | Deploys the payment service first using sync wave `10`. |
| `prod/backend-api.yaml` | Deploys the backend API after payment service using sync wave `20`. |
| `prod/frontend.yaml` | Deploys the frontend last using sync wave `30`. |

| `prod/foundation.yaml` | Namespaces, storage and workload protections. |
| `prod/external-secrets.yaml` | Secret operator and CRDs. |
| `prod/vault-secrets.yaml` | Namespaced Vault mappings. |
| `prod/logging.yaml` | Loki and Fluent Bit. |
| `prod/observability.yaml` | Monitoring chart, service discovery, alerts and dashboards. |

All applications use automated sync, self-healing, pruning, server-side apply and retries. Source charts and production values live in separate paths of the same Git repository. Upstream monitoring and secret operator chart versions are pinned. Review [the bootstrap prerequisites](../../../operations/RUNBOOK.md) before enabling sync.
