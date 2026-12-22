output "security_group_id" {
  description = "Security group ID assigned to module-managed virtual machines."
  value       = aws_security_group.this.id
}

output "instance_ids" {
  description = "Instance IDs keyed by instance name."
  value       = { for name, instance in aws_instance.this : name => instance.id }
}

output "private_ips" {
  description = "Private IP addresses keyed by instance name."
  value       = { for name, instance in aws_instance.this : name => instance.private_ip }
}

output "public_ips" {
  description = "Public IP addresses keyed by instance name."
  value       = { for name, instance in aws_instance.this : name => instance.public_ip }
}

