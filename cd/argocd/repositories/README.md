# ArgoCD Repositories

Repository manifests register Git and Helm sources with ArgoCD.

## Files

| File | Purpose |
| --- | --- |
| `application-source-repository.yaml` | Registers the application/platform source repository. |
| `platform-helm-repositories.yaml` | Registers trusted upstream Helm repositories for platform components. |

## Security Notes

- Bootstrap expects an existing read-only repository connection. The Git repository manifest is a reference, not a credential.
- Do not commit real SSH private keys or tokens.
- In production, create these repository secrets through External Secrets, Vault, or a sealed-secret workflow.
- Prefer read-only deploy keys for ArgoCD repository access.
- Review GitOps paths separately from application code within this repository.

