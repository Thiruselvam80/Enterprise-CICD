# ArgoCD Projects

ArgoCD `AppProject` resources define governance boundaries.

## Files

| File | Purpose |
| --- | --- |
| `applications-project.yaml` | Allows application Helm charts to deploy only into application namespaces. |
| `platform-project.yaml` | Allows platform components to manage shared platform namespaces and cluster-level resources. |

## Best Practices

- Use projects to separate application teams from platform administrators.
- Restrict source repositories.
- Restrict destination namespaces.
- Allow only the Kubernetes resource types each project needs.
- Enable orphaned resource warnings to detect unmanaged drift.
- Use project roles for team-level RBAC instead of broad cluster access.

