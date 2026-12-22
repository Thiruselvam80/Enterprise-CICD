# Virtual Machines Module

Creates controlled EC2 virtual machines for platform utility use cases such as bastion access, admin runners, or temporary operational hosts.

## Files

| File | Purpose |
| --- | --- |
| `variables.tf` | Defines AMI selection, VM map, security group rules, VPC inputs, and tags. |
| `main.tf` | Creates a security group and EC2 instances with encrypted root volumes, IMDSv2, and detailed monitoring. |
| `outputs.tf` | Exposes instance IDs, private IPs, public IPs, and the security group ID. |

## Production Notes

- Prefer private subnets.
- Use SSM Session Manager instead of public SSH wherever possible.
- Require IMDSv2.
- Encrypt all root volumes.
- Keep ingress rules empty unless access is explicitly approved.

