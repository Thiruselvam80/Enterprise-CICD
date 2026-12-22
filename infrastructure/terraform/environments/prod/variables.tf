variable "aws_region" {
  description = "AWS region for production infrastructure."
  type        = string
}

variable "project_name" {
  description = "Project name used for resource names and tags."
  type        = string
  default     = "enterprise-devops"
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "prod"
}

variable "owner" {
  description = "Owning team for tagging and accountability."
  type        = string
  default     = "platform-engineering"
}

variable "cost_center" {
  description = "Cost center tag value."
  type        = string
  default     = "devops"
}

variable "vpc_cidr" {
  description = "Production VPC CIDR block."
  type        = string
}

variable "availability_zones" {
  description = "Availability zones used by production infrastructure."
  type        = list(string)
}

variable "public_subnets" {
  description = "Public subnet CIDR map."
  type        = map(string)
}

variable "private_subnets" {
  description = "Private subnet CIDR map."
  type        = map(string)
}

variable "database_subnets" {
  description = "Database subnet CIDR map."
  type        = map(string)
  default     = {}
}

variable "cluster_version" {
  description = "EKS Kubernetes version."
  type        = string
}

variable "node_groups" {
  description = "EKS managed node group definitions."
  type = map(object({
    instance_types = optional(list(string), ["t3.large"])
    capacity_type  = optional(string, "ON_DEMAND")
    ami_type       = optional(string, "AL2023_x86_64_STANDARD")
    disk_size      = optional(number, 80)
    desired_size   = optional(number, 3)
    min_size       = optional(number, 3)
    max_size       = optional(number, 9)
    labels         = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = optional(string)
      effect = string
    })), [])
  }))
}

variable "vm_instances" {
  description = "Optional production utility virtual machines."
  type = map(object({
    subnet_name                   = string
    instance_type                 = optional(string, "t3.small")
    key_name                      = optional(string)
    associate_public_ip_address   = optional(bool, false)
    iam_instance_profile          = optional(string)
    user_data                     = optional(string)
    root_volume_size              = optional(number, 50)
    root_volume_type              = optional(string, "gp3")
    additional_security_group_ids = optional(list(string), [])
  }))
  default = {}
}

variable "vm_ingress_rules" {
  description = "Ingress rules for utility virtual machines."
  type = list(object({
    description = string
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
  }))
  default = []
}

variable "alb_certificate_arn" {
  description = "ACM certificate ARN for production HTTPS load balancer."
  type        = string
  default     = ""
}

variable "alb_ingress_cidr_blocks" {
  description = "CIDR blocks allowed to reach the production load balancer."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "storage_buckets" {
  description = "Production storage buckets."
  type = map(object({
    name                       = string
    versioning_enabled         = optional(bool, true)
    force_destroy              = optional(bool, false)
    noncurrent_expiration_days = optional(number, 365)
    access_log_bucket          = optional(string, "")
    access_log_prefix          = optional(string, "")
  }))
}

variable "enable_efs" {
  description = "Whether to create production EFS."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Additional production tags."
  type        = map(string)
  default     = {}
}

