# Terraform Backend Bootstrap

This folder creates the remote-state foundation used by all Terraform environments.

## Files

| File | Purpose |
| --- | --- |
| `versions.tf` | Pins the Terraform and AWS provider requirements. |
| `providers.tf` | Configures the AWS provider and default tags. |
| `variables.tf` | Declares input variables for region, bucket, lock table, and tags. |
| `main.tf` | Creates the encrypted S3 state bucket, DynamoDB lock table, KMS key, and lifecycle policy. |
| `outputs.tf` | Exposes backend resource names and the KMS key ARN. |
| `terraform.tfvars.example` | Example values for bootstrapping the backend. |

## State Management Best Practices

- Run this backend bootstrap once before creating environments.
- Keep state in an encrypted, versioned S3 bucket.
- Use DynamoDB locking to prevent concurrent state writes.
- Enable point-in-time recovery on the lock table.
- Restrict backend access through IAM least privilege.
- Never commit real `terraform.tfvars` files with sensitive values.

