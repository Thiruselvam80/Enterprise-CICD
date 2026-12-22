# RBAC

This folder stores Kubernetes access-control manifests.

Use it for ServiceAccounts, Roles, ClusterRoles, RoleBindings, and ClusterRoleBindings.

Production expectations:

- Least-privilege permissions.
- Separate service accounts per platform component.
- No broad cluster-admin access for application workloads.
- Human access controlled through identity provider groups.

