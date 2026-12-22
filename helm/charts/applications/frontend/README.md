# Frontend Helm Chart

Production Helm chart for the Flask frontend service.

## Files

| File | Purpose |
| --- | --- |
| `Chart.yaml` | Helm chart metadata, version, app version, maintainers, and chart type. |
| `values.yaml` | Production defaults for image, replicas, config, resources, probes, ingress, autoscaling, affinity, and tolerations. |
| `.helmignore` | Excludes local/editor files from packaged chart artifacts. |
| `templates/_helpers.tpl` | Shared template helpers for names, labels, service account, and secret names. |
| `templates/serviceaccount.yaml` | Creates a dedicated service account with token automount disabled by default. |
| `templates/configmap.yaml` | Stores non-sensitive runtime configuration such as port, log level, and backend API URL. |
| `templates/secret.yaml` | Optional secret template. Disabled by default because production secrets should come from Vault or External Secrets. |
| `templates/deployment.yaml` | Defines the workload, replicas, rolling update strategy, probes, resources, security context, affinity, tolerations, and image settings. |
| `templates/service.yaml` | Creates the stable ClusterIP service for HTTP and Prometheus scraping. |
| `templates/ingress.yaml` | Exposes the frontend through an ingress controller with TLS support. |
| `templates/hpa.yaml` | Enables CPU and memory based autoscaling with conservative scale behavior. |
| `templates/NOTES.txt` | Prints useful release information after installation. |

## Production Notes

- Set `image.tag` to an immutable CI-generated tag.
- Keep `secret.enabled=false` unless you intentionally manage secrets through Helm.
- Use Vault or External Secrets for real credentials.
- Keep resource requests and limits aligned with production load testing.
- Keep ingress TLS enabled for all external traffic.

