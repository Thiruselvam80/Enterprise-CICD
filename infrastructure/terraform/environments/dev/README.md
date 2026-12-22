# Development Terraform Environment

This folder is reserved for the development infrastructure composition.

Recommended approach:

1. Start from `../prod`.
2. Reduce node sizes and replica capacity.
3. Use smaller CIDR ranges if appropriate.
4. Keep the same module interfaces as production.
5. Use `../../backends/dev.s3.hcl` for remote state.

## Expected Files

| File | Purpose |
| --- | --- |
| `versions.tf` | Terraform/provider version pins and backend declaration. |
| `providers.tf` | Provider configuration. |
| `variables.tf` | Development input variables. |
| `locals.tf` | Shared local values and tags. |
| `main.tf` | Module composition for development. |
| `outputs.tf` | Development infrastructure outputs. |
| `terraform.tfvars.example` | Example development values. |

