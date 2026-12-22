# ArgoCD App Of Apps

The app-of-apps pattern lets one root ArgoCD Application manage child Applications.

## Files

| File | Purpose |
| --- | --- |
| `root-applications-prod.yaml` | Root production application that manages all production service applications. |

## Workflow

1. Apply the root application once.
2. The root application reads `cd/argocd/applications/prod`.
3. ArgoCD creates or updates the child Applications.
4. Each child Application deploys its own Helm chart.

