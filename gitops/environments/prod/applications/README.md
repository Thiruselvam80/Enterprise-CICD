# Production Application Values

This folder stores production-specific Helm values consumed by ArgoCD.

Jenkins updates the `image.tag` fields after a successful build, test, SonarQube scan, Docker build, Trivy scan, and Harbor push.

ArgoCD watches these values and reconciles Kubernetes from Git.

This directory is the GitOps source in the same repository. Set the verified image.digest before production sync. Jenkins writes the digest alongside the tag.
