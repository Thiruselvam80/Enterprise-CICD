# ArgoCD GitOps Configuration

This directory contains the ArgoCD configuration for the enterprise DevOps platform.

## Structure

```text
cd/argocd/
+---applications
|   \---prod
+---app-of-apps
+---bootstrap
+---projects
+---repositories
+---rollback
+---sync-policies
\---sync-waves
```

## GitOps Workflow

1. A developer merges application code.
2. Jenkins checks out the code, installs dependencies, runs tests, scans with SonarQube, builds the image, scans with Trivy, and pushes the approved image to Harbor.
3. Jenkins updates the GitOps desired state by changing the Helm image tag.
4. Jenkins commits the GitOps change to the protected Git branch.
5. ArgoCD detects the Git commit.
6. ArgoCD renders the Helm chart.
7. ArgoCD compares the rendered manifests with the live Kubernetes cluster.
8. Automatic sync applies the change.
9. Self-healing restores drift if live resources are manually changed.
10. Pruning removes resources that were intentionally removed from Git.
11. Rollback is performed by reverting the GitOps commit and allowing ArgoCD to reconcile.

## Component Explanation

| Folder | Purpose |
| --- | --- |
| `projects/` | AppProject governance boundaries for source repos, destinations, resource types, and roles. |
| `repositories/` | ArgoCD repository registration manifests for Git and Helm sources. |
| `applications/` | ArgoCD Applications for the frontend, backend API, and payment service. |
| `app-of-apps/` | Root Application that manages child Applications. |
| `bootstrap/` | Initial self-management entry point for ArgoCD configuration. |
| `sync-policies/` | Sync behavior reference for automatic sync, self-healing, pruning, and retries. |
| `sync-waves/` | Deployment ordering model for dependent services. |
| `rollback/` | Git-first rollback policy and emergency rollback runbook. |

## Production Best Practices

- Jenkins never deploys directly to Kubernetes.
- ArgoCD is the only deployment reconciler.
- Git is the source of truth for desired state.
- Use protected branches and pull request approvals for production.
- Use immutable image tags from Harbor.
- Store repository credentials in Vault or External Secrets.
- Keep `prune=true`, `selfHeal=true`, and `allowEmpty=false` together.
- Use AppProjects to restrict source repositories and destination namespaces.
- Prefer Git revert for rollback.

