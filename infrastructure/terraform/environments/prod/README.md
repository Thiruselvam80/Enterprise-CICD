# Production Terraform Environment

This folder composes reusable Terraform modules into the production infrastructure stack.

## Files

| File | Purpose |
| --- | --- |
| `versions.tf` | Pins Terraform and provider versions and declares the S3 backend block. |
| `providers.tf` | Configures the AWS provider and default tags. |
| `variables.tf` | Declares all production input variables. |
| `locals.tf` | Builds common tags, the cluster name, and derived VM subnet mappings. |
| `main.tf` | Instantiates networking, Kubernetes cluster, virtual machine, load balancer, and storage modules. |
| `outputs.tf` | Exposes key production outputs such as VPC ID, subnet IDs, cluster endpoint, ALB DNS name, and storage IDs. |
| `terraform.tfvars.example` | Example production values. Copy it outside Git as `terraform.tfvars` and replace placeholders. |

## Usage

```bash
terraform init -backend-config=../../backends/prod.s3.hcl
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

## Production Notes

- Replace all example bucket names and certificate ARNs.
- Keep `terraform.tfvars` out of Git.
- Use private Kubernetes API endpoint access.
- Keep NAT gateways enabled for private subnet egress.
- Use at least three availability zones.
- Use immutable module versions once these modules move to a shared module registry.

