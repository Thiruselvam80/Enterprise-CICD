# ArgoCD Bootstrap

Bootstrap manifests are applied after ArgoCD itself is installed.

## Files

| File | Purpose |
| --- | --- |
| `bootstrap.yaml` | Self-managing bootstrap Application for ArgoCD projects, repositories, and child applications. |

## Best Practices

- Bootstrap once, then let ArgoCD manage its own configuration.
- Keep repository credentials out of Git.
- Use protected branches for all bootstrap and GitOps changes.
- Review bootstrap changes carefully because they affect the deployment control plane.

