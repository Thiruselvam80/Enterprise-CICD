output "load_balancer_arn" {
  description = "Load balancer ARN."
  value       = aws_lb.this.arn
}

output "load_balancer_dns_name" {
  description = "Load balancer DNS name."
  value       = aws_lb.this.dns_name
}

output "load_balancer_zone_id" {
  description = "Load balancer hosted zone ID."
  value       = aws_lb.this.zone_id
}

output "security_group_id" {
  description = "Load balancer security group ID."
  value       = aws_security_group.this.id
}

output "target_group_arns" {
  description = "Target group ARNs keyed by target group name."
  value       = { for name, target_group in aws_lb_target_group.this : name => target_group.arn }
}

output "listener_arns" {
  description = "Listener ARNs."
  value = {
    http          = try(aws_lb_listener.http[0].arn, null)
    http_redirect = try(aws_lb_listener.http_redirect[0].arn, null)
    https         = try(aws_lb_listener.https[0].arn, null)
  }
}

