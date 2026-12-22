# ArgoCD Rollback

Rollback in this platform is Git-first.

ArgoCD should normally reconcile the cluster from Git. That means the safest rollback is to revert the GitOps commit that introduced the bad image tag or configuration change.

## Preferred Rollback Flow

1. Identify the bad ArgoCD Application revision.
2. Revert the GitOps commit that changed the Helm values or application config.
3. Open a pull request against the protected GitOps branch.
4. Review and approve the rollback.
5. Merge the rollback commit.
6. Let ArgoCD automatically sync the previous desired state.
7. Validate application health, metrics, logs, and user impact.

## Emergency Rollback Flow

Use ArgoCD's direct rollback only when the Git revert path is too slow for an active incident.

Example:

```bash
argocd app history frontend-prod
argocd app rollback frontend-prod <history-id>
```

After an emergency rollback, immediately commit the matching desired state back to Git so ArgoCD and Git agree again.

## Best Practices

- Prefer immutable image tags.
- Keep `revisionHistoryLimit` high enough for audit and emergency recovery.
- Do not use mutable tags as rollback targets.
- Do not patch Kubernetes resources manually for normal rollback.
- Record the incident reference, restored image tag, approver, and validation result.

