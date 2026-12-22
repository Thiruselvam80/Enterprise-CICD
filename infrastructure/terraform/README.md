# Terraform Infrastructure Layer

This directory contains reusable Terraform modules, remote-state configuration, and environment compositions for the enterprise DevOps platform.

## Structure

```text
infrastructure/terraform/
+---backends
|   +---bootstrap
|   +---dev.s3.hcl
|   +---staging.s3.hcl
|   \---prod.s3.hcl
+---modules
|   +---networking
|   +---virtual-machines
|   +---kubernetes-cluster
|   +---load-balancer
|   \---storage
\---environments
    +---dev
    +---staging
    \---prod
```

## Folder Explanation

| Folder | Purpose |
| --- | --- |
| `backends/` | Remote Terraform state configuration and backend bootstrap resources. |
| `modules/` | Reusable Terraform modules used by each environment. |
| `environments/dev/` | Development environment composition placeholder. |
| `environments/staging/` | Staging environment composition placeholder. |
| `environments/prod/` | Production environment composition using all reusable modules. |

## Production Environment Files

| File | Purpose |
| --- | --- |
| `environments/prod/versions.tf` | Pins Terraform/provider versions and declares the S3 backend block. |
| `environments/prod/providers.tf` | Configures AWS provider defaults. |
| `environments/prod/variables.tf` | Defines all production inputs. |
| `environments/prod/locals.tf` | Defines shared tags and derived values. |
| `environments/prod/main.tf` | Calls the reusable modules. |
| `environments/prod/outputs.tf` | Exposes infrastructure outputs. |
| `environments/prod/terraform.tfvars.example` | Example production variable values. |
| `environments/prod/README.md` | Production usage and file explanation. |

## State Management

State is configured for S3 with DynamoDB locking.

Recommended flow:

```bash
cd infrastructure/terraform/backends/bootstrap
terraform init
terraform apply -var-file=terraform.tfvars

cd ../../environments/prod
terraform init -backend-config=../../backends/prod.s3.hcl
terraform plan -var-file=terraform.tfvars
```

## Enterprise Best Practices

- Keep Terraform state remote, encrypted, versioned, and locked.
- Never commit real `terraform.tfvars` files.
- Use pull requests for infrastructure changes.
- Run `terraform fmt`, `terraform validate`, security scanning, and policy checks in CI.
- Promote infrastructure changes through dev, staging, then prod.
- Use reusable modules with explicit inputs and outputs.
- Keep production Kubernetes private by default.
- Store secrets in Vault or cloud secret managers, not Terraform variables unless absolutely necessary.

