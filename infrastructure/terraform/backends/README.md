# Terraform Backend Configuration

This folder contains backend configuration for remote Terraform state.

## Files

| File | Purpose |
| --- | --- |
| `bootstrap/` | Terraform code that creates the remote state S3 bucket, DynamoDB lock table, and KMS key. |
| `dev.s3.hcl` | Backend config for the development environment state file. |
| `staging.s3.hcl` | Backend config for the staging environment state file. |
| `prod.s3.hcl` | Backend config for the production environment state file. |

## Usage

Initialize an environment with the matching backend file:

```bash
terraform init -backend-config=../../backends/prod.s3.hcl
```

Replace example bucket/table names before using this in a real account.

