# StorageClasses

This folder stores Kubernetes StorageClass definitions and storage policy references.

Use it to define storage behavior for persistent workloads such as Jenkins, Harbor, SonarQube, Vault, Prometheus, Grafana, and Loki.

Production expectations:

- Encrypted persistent volumes.
- Backup-aware storage classes.
- Clear reclaim policies.
- Separate performance tiers for databases, logs, and general workloads.

