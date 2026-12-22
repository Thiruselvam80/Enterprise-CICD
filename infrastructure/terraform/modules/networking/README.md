# Networking Module

Creates the foundational AWS network for the platform.

## Files

| File | Purpose |
| --- | --- |
| `variables.tf` | Defines VPC CIDR, subnet maps, availability zones, NAT settings, DNS settings, and tags. |
| `main.tf` | Creates VPC, internet gateway, public/private/database subnets, NAT gateways, route tables, and associations. |
| `outputs.tf` | Exposes VPC, subnet, and NAT gateway IDs for downstream modules. |

## Production Notes

- Use at least three availability zones in production.
- Keep workloads in private subnets.
- Use public subnets only for load balancers and NAT gateways.
- Keep database subnets isolated from internet egress.
- Tag subnets for Kubernetes load balancer discovery.

