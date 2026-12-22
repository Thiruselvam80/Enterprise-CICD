# Harbor Registry Configuration

This directory defines the desired Harbor registry configuration for the enterprise DevOps platform.

These files are declarative design artifacts. Apply them through the Harbor UI, Harbor CLI, or Harbor API after Harbor is running. Do not commit Harbor robot secrets, admin passwords, signing keys, or registry endpoint passwords.

## Structure

```text
containers/harbor/
+---projects
|   \---projects.yaml
+---repositories
|   \---repositories.yaml
+---robot-accounts
|   \---robot-accounts.yaml
+---retention-policies
|   \---retention-policies.yaml
+---immutability
|   \---immutability-rules.yaml
+---image-signing
|   \---image-signing-policy.yaml
\---replication
    \---replication-rules.yaml
```

## Component Explanation

| Area | Purpose |
| --- | --- |
| `projects/` | Defines Harbor projects, visibility, quotas, ownership, scanning, vulnerability prevention, and content trust posture. |
| `repositories/` | Defines approved repositories, service ownership, tag strategy, and required OCI metadata. Harbor creates repositories when images are first pushed. |
| `robot-accounts/` | Defines scoped automation accounts for Jenkins, ArgoCD/Kubernetes pulls, security scanning, and replication. |
| `retention-policies/` | Defines cleanup rules that preserve production traceability while limiting CI and sandbox storage growth. |
| `immutability/` | Defines tag immutability rules so release and build tags cannot be overwritten. |
| `image-signing/` | Defines Cosign-based signing and verification policy. |
| `replication/` | Defines DR, edge, and upstream mirroring rules. |

## Enterprise Best Practices

- Keep projects private by default.
- Separate application, platform, base-image, security, observability, and sandbox projects.
- Enable scan-on-push for every controlled project.
- Block pulls for images with vulnerabilities at or above the agreed severity threshold.
- Use Cosign signing for OCI artifacts and enforce signed-image pulls on production projects.
- Use immutable tags for release, production, and commit/build tags.
- Keep only operational convenience tags mutable, such as `dev-latest` or `prod-latest`.
- Use project-scoped robot accounts whenever possible.
- Rotate robot account secrets and store them in Vault or Jenkins credentials, never in Git.
- Give CI push access only to the projects it owns.
- Give runtime systems pull-only access.
- Do not grant delete permissions to normal CI accounts.
- Use retention policies to control storage growth without deleting production release traceability.
- Replicate production and base images to a DR registry.
- Replicate signed artifacts using scheduled/manual rules so the image and signature arrive together.
- Keep upstream mirroring curated; do not mirror entire public registries blindly.
- Export Harbor audit events to the enterprise SIEM.
- Back up Harbor PostgreSQL metadata and registry object storage.

## Official Harbor References

- [Project configuration](https://goharbor.io/docs/main/working-with-projects/project-configuration/)
- [Robot accounts](https://goharbor.io/docs/2.12.0/administration/robot-accounts/)
- [Cosign and Notary signing](https://goharbor.io/docs/2.8.0/working-with-projects/working-with-images/sign-images/)
- [Replication](https://goharbor.io/docs/2.10.0/administration/configuring-replication/)
- [Tag retention](https://goharbor.io/cli-docs/cli-docs/harbor-tag-retention/)
- [Tag immutability](https://goharbor.io/docs/edge/working-with-projects/working-with-images/create-tag-immutability-rules/)

