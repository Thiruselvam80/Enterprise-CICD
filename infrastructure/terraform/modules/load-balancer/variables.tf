variable "project_name" {
  description = "Project name used in resource names and tags."
  type        = string
}

variable "environment" {
  description = "Environment name such as dev, staging, or prod."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where the load balancer is created."
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for the load balancer."
  type        = list(string)
}

variable "internal" {
  description = "Whether the load balancer is internal."
  type        = bool
  default     = false
}

variable "ingress_cidr_blocks" {
  description = "CIDR blocks allowed to reach the load balancer."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "certificate_arn" {
  description = "ACM certificate ARN for HTTPS. If empty, HTTP is used."
  type        = string
  default     = ""
}

variable "enable_deletion_protection" {
  description = "Whether deletion protection is enabled."
  type        = bool
  default     = true
}

variable "access_logs" {
  description = "Access log configuration."
  type = object({
    enabled = bool
    bucket  = string
    prefix  = string
  })
  default = {
    enabled = false
    bucket  = ""
    prefix  = ""
  }
}

variable "target_groups" {
  description = "Target groups created behind the load balancer."
  type = map(object({
    port              = number
    protocol          = optional(string, "HTTP")
    target_type       = optional(string, "ip")
    health_check_path = optional(string, "/health")
    health_check_port = optional(string, "traffic-port")
    matcher           = optional(string, "200-399")
  }))
}

variable "default_target_group_name" {
  description = "Target group key used by the default listener action."
  type        = string
}

variable "tags" {
  description = "Additional tags applied to all resources."
  type        = map(string)
  default     = {}
}

