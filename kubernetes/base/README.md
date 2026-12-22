# Base Manifests

This folder stores reusable Kubernetes baseline manifests.

Base manifests should be environment-neutral and safe to reuse across dev, staging, and production. Environment-specific changes belong in overlays or dedicated environment folders.

Suggested organization:

- `platform/` for shared platform components.
- `applications/` for reusable application workload definitions.

