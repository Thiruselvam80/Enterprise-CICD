# Kubernetes Cluster Module

Creates an Amazon EKS cluster for running the DevOps platform and application workloads.

## Files

| File | Purpose |
| --- | --- |
| `variables.tf` | Defines cluster version, subnet IDs, API endpoint access, logging, encryption, node groups, add-ons, and tags. |
| `main.tf` | Creates KMS encryption, IAM roles, EKS control plane, CloudWatch log group, managed node groups, and EKS add-ons. |
| `outputs.tf` | Exposes cluster name, endpoint, OIDC issuer, security group, node groups, and IAM role ARNs. |

## Production Notes

- Keep endpoint private by default.
- Enable all control plane logs.
- Encrypt Kubernetes secrets with KMS.
- Use managed node groups across private subnets.
- Keep node groups separated by workload type when needed.
- Install core add-ons through Terraform, then use ArgoCD for in-cluster platform workloads.

