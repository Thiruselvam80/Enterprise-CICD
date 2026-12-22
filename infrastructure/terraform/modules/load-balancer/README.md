# Load Balancer Module

Creates an Application Load Balancer for platform entry points.

## Files

| File | Purpose |
| --- | --- |
| `variables.tf` | Defines VPC, subnets, listener TLS settings, ingress CIDRs, access logs, target groups, and tags. |
| `main.tf` | Creates the ALB, security group, target groups, HTTP redirect listener, HTTP listener, and HTTPS listener. |
| `outputs.tf` | Exposes ALB DNS, zone ID, security group, listener ARNs, and target group ARNs. |

## Production Notes

- Use HTTPS with ACM certificates in production.
- Enable deletion protection for production.
- Enable access logs to an encrypted S3 bucket.
- Keep ingress CIDRs restricted when the load balancer is internal.
- Use Kubernetes ingress controllers for most service routing once the cluster layer is active.

