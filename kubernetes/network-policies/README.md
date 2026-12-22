# Network Policies

This folder stores Kubernetes NetworkPolicy manifests.

Use it to control namespace and pod communication. The default production posture should deny unnecessary traffic and explicitly allow required flows.

Production expectations:

- Default deny ingress for sensitive namespaces.
- Default deny egress where practical.
- Explicit allow rules for CI/CD, registry, secrets, observability, and ingress paths.
- Separate policies for platform services and application workloads.

