# Production Manifests

This folder stores production-specific Kubernetes manifests, patches, and overrides.

Use this layer for hardened replicas, resource limits, production ingress hosts, production storage classes, strict network policies, production RBAC bindings, and production-only configuration.

Suggested organization:

- `platform/` for production platform services.
- `applications/` for production application workloads.

