# Payment Service Helm Chart

Production Helm chart for the FastAPI payment service.

## Files

| File | Purpose |
| --- | --- |
| `Chart.yaml` | Helm chart metadata, version, app version, maintainers, and chart type. |
| `values.yaml` | Production defaults for image, replicas, payment configuration, resources, probes, service exposure, autoscaling, affinity, and tolerations. |
| `.helmignore` | Excludes local/editor files from packaged chart artifacts. |
| `templates/_helpers.tpl` | Shared template helpers for names, labels, service account, and secret names. |
| `templates/serviceaccount.yaml` | Creates a dedicated service account with token automount disabled by default. |
| `templates/configmap.yaml` | Stores non-sensitive runtime configuration such as port, log level, provider mode, and currency settings. |
| `templates/secret.yaml` | Optional secret template for provider credentials. Disabled by default because production secrets should come from Vault or External Secrets. |
| `templates/deployment.yaml` | Defines the workload, rolling update strategy, probes, resources, security context, affinity, tolerations, and image settings. |
| `templates/service.yaml` | Creates the internal ClusterIP service for HTTP and Prometheus scraping. |
| `templates/ingress.yaml` | Optional ingress. Disabled by default because payment services should usually be private. |
| `templates/hpa.yaml` | Enables CPU and memory based autoscaling with conservative payment-service scale behavior. |
| `templates/NOTES.txt` | Prints useful release information after installation. |

## Production Notes

- Set `image.tag` to an immutable CI-generated tag.
- Keep ingress disabled unless there is a specific approved internal exposure requirement.
- Replace `PAYMENT_PROVIDER=mock` when a real provider adapter is integrated.
- Store provider credentials in Vault or External Secrets.
- Treat payment logs as sensitive operational data and route them through the approved logging pipeline.

