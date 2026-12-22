# Kubernetes Setup

This directory contains Kubernetes-native platform configuration for the enterprise DevOps platform.

The structure separates reusable baseline manifests from production-specific configuration. This keeps the platform easy to extend while making promotion and review safer.

## Folder Overview

| Folder | Purpose |
| --- | --- |
| `namespaces/` | Namespace definitions for platform, security, observability, CI/CD, and application workloads. |
| `ingress/` | Ingress controllers, ingress classes, routes, TLS entry points, and external access rules. |
| `storage-classes/` | StorageClass definitions and storage policy references for persistent workloads. |
| `rbac/` | ServiceAccounts, Roles, ClusterRoles, RoleBindings, and ClusterRoleBindings. |
| `network-policies/` | Kubernetes NetworkPolicy resources that restrict pod-to-pod and namespace traffic. |
| `secrets/` | Secret integration manifests, secret references, and External Secrets resources. Do not store plaintext secrets here. |
| `configmaps/` | Shared non-sensitive configuration consumed by platform services and workloads. |
| `base/` | Reusable baseline manifests that apply across environments. |
| `production/` | Production-specific manifests, patches, overrides, and hardening configuration. |

## Design Rules

- Keep reusable defaults in `base/`.
- Keep production-only configuration in `production/`.
- Do not commit plaintext secrets.
- Prefer Vault and External Secrets for secret delivery.
- Use RBAC least privilege by default.
- Use NetworkPolicies to make allowed communication explicit.
- Keep environment-specific values separate from shared platform defaults.

