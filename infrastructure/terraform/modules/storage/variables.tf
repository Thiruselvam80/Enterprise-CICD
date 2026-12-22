variable "project_name" {
  description = "Project name used in resource names and tags."
  type        = string
}

variable "environment" {
  description = "Environment name such as dev, staging, or prod."
  type        = string
}

variable "buckets" {
  description = "S3 buckets to create."
  type = map(object({
    name                         = string
    versioning_enabled           = optional(bool, true)
    force_destroy                = optional(bool, false)
    noncurrent_expiration_days   = optional(number, 90)
    access_log_bucket            = optional(string, "")
    access_log_prefix            = optional(string, "")
  }))
  default = {}
}

variable "enable_efs" {
  description = "Whether to create an encrypted EFS file system."
  type        = bool
  default     = false
}

variable "efs_name" {
  description = "EFS name suffix."
  type        = string
  default     = "shared"
}

variable "vpc_id" {
  description = "VPC ID for EFS security group."
  type        = string
  default     = ""
}

variable "efs_subnet_ids" {
  description = "Subnet IDs where EFS mount targets are created."
  type        = list(string)
  default     = []
}

variable "efs_allowed_security_group_ids" {
  description = "Security groups allowed to mount EFS."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Additional tags applied to all resources."
  type        = map(string)
  default     = {}
}

