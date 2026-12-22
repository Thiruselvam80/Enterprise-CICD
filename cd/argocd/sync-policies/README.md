# ArgoCD Sync Policies

Sync policy is defined directly inside each ArgoCD `Application`.

## Enabled Policy

| Setting | Value | Purpose |
| --- | --- | --- |
| `automated.prune` | `true` | Removes Kubernetes resources that were deleted from Git. |
| `automated.selfHeal` | `true` | Restores live resources if someone changes them outside Git. |
| `automated.allowEmpty` | `false` | Prevents accidental deletion when a chart renders no resources. |
| `CreateNamespace` | `true` | Allows ArgoCD to create the target namespace. |
| `PrunePropagationPolicy` | `foreground` | Ensures Kubernetes dependents are cleaned up safely. |
| `PruneLast` | `true` | Applies new desired state before pruning old resources. |
| `ApplyOutOfSyncOnly` | `true` | Reduces unnecessary apply operations. |
| `RespectIgnoreDifferences` | `true` | Honors configured diff ignore rules. |
| `ServerSideApply` | `true` | Uses server-side apply for safer field ownership. |

## Automatic Sync

Automatic sync means ArgoCD reconciles the cluster when the Git desired state changes.

Jenkins updates the GitOps repository after build, test, scan, and Harbor push succeed. ArgoCD then detects the Git commit and applies the Helm chart change to Kubernetes.

## Self Healing

Self-healing means ArgoCD repairs cluster drift.

If someone manually changes a managed Deployment, Service, Ingress, ConfigMap, or HPA, ArgoCD compares the live cluster against Git and restores the Git-defined state.

## Pruning

Pruning means ArgoCD deletes resources that were removed from Git.

This keeps the cluster clean, but it must be paired with pull request reviews, `allowEmpty=false`, and protected branches.

