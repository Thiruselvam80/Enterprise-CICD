# ArgoCD Sync Waves

Sync waves control deployment order when multiple ArgoCD Applications are synchronized together.

## Application Order

| Wave | Application | Reason |
| --- | --- | --- |
| 0 | foundation-prod | Namespace, storage and application controls. |
| 1 | external-secrets-prod | Install secret CRDs and controller. |
| 2 | vault-secrets-prod | Provision secret references. |
| 4 | logging-prod | Collect application logs. |
| `5` | `observability-prod` | Monitoring starts before application workloads so deployments are visible immediately. |
| `10` | `payment-service-prod` | Internal dependency starts first. |
| `20` | `backend-api-prod` | Backend depends on payment service readiness. |
| `30` | `frontend-prod` | Frontend depends on backend API availability. |

## Best Practices

- Keep platform prerequisites in lower waves.
- Put databases, secrets, and internal services before public APIs.
- Put frontend applications after APIs.
- Avoid unnecessary wave complexity.
