# Terraform Modules

This directory contains reusable infrastructure modules.

## Modules

| Module | Purpose |
| --- | --- |
| `networking/` | VPC, subnets, internet gateway, NAT gateways, route tables, and subnet outputs. |
| `virtual-machines/` | Controlled EC2 utility hosts with hardened defaults. |
| `kubernetes-cluster/` | EKS control plane, node groups, add-ons, logging, IAM roles, and secrets encryption. |
| `load-balancer/` | Application Load Balancer, listeners, target groups, security group, and access logging support. |
| `storage/` | Encrypted S3 buckets, lifecycle rules, optional access logging, and optional EFS. |

## Module Design Rules

- Modules are reusable across dev, staging, and production.
- Modules do not hard-code environment names.
- Modules expose outputs needed by downstream modules.
- Modules receive tags from the environment layer.
- Modules avoid provider configuration internally.

