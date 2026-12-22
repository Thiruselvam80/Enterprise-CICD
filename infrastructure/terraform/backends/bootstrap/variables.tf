variable "aws_region" {
  description = "AWS region where the Terraform backend resources are created."
  type        = string
}

variable "project_name" {
  description = "Project prefix used for backend resource names."
  type        = string
}

variable "environment" {
  description = "Environment name for backend ownership metadata."
  type        = string
  default     = "shared"
}

variable "state_bucket_name" {
  description = "Globally unique S3 bucket name for Terraform state."
  type        = string
}

variable "lock_table_name" {
  description = "DynamoDB table name for Terraform state locking."
  type        = string
}

variable "tags" {
  description = "Additional tags applied to backend resources."
  type        = map(string)
  default     = {}
}

