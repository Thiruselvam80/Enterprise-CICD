# Storage Module

Creates encrypted storage resources for platform artifacts, logs, backups, and optional shared file storage.

## Files

| File | Purpose |
| --- | --- |
| `variables.tf` | Defines S3 bucket map, EFS settings, network inputs, security group access, and tags. |
| `main.tf` | Creates a KMS key, S3 buckets, public access blocks, versioning, encryption, lifecycle rules, optional access logs, optional EFS, and mount targets. |
| `outputs.tf` | Exposes bucket names, bucket ARNs, KMS key ARN, EFS ID, EFS security group, and mount target IDs. |

## Production Notes

- Encrypt all buckets with KMS.
- Enable versioning for artifacts and backups.
- Block all public access.
- Use lifecycle rules to manage storage cost.
- Use EFS only when a workload truly needs shared file storage.
- Restrict EFS access by security group.

