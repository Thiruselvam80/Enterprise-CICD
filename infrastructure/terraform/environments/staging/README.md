# Staging Terraform Environment

This folder is reserved for the staging infrastructure composition.

Recommended approach:

1. Start from `../prod`.
2. Keep topology close to production.
3. Use smaller node counts if budget requires it.
4. Use production-like security, logging, and state management.
5. Use `../../backends/staging.s3.hcl` for remote state.

## Expected Files

| File | Purpose |
| --- | --- |
| `versions.tf` | Terraform/provider version pins and backend declaration. |
| `providers.tf` | Provider configuration. |
| `variables.tf` | Staging input variables. |
| `locals.tf` | Shared local values and tags. |
| `main.tf` | Module composition for staging. |
| `outputs.tf` | Staging infrastructure outputs. |
| `terraform.tfvars.example` | Example staging values. |

