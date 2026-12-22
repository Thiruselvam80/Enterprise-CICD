variable "project_name" {
  description = "Project name used in resource names and tags."
  type        = string
}

variable "environment" {
  description = "Environment name such as dev, staging, or prod."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where the virtual machines are created."
  type        = string
}

variable "ami_id" {
  description = "AMI ID. If empty, the latest Amazon Linux 2023 AMI is used."
  type        = string
  default     = ""
}

variable "ingress_rules" {
  description = "Ingress rules for the VM security group."
  type = list(object({
    description = string
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
  }))
  default = []
}

variable "egress_cidr_blocks" {
  description = "Allowed egress CIDR blocks for VM traffic."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "instances" {
  description = "Map of virtual machine definitions."
  type = map(object({
    subnet_id                    = string
    instance_type                = optional(string, "t3.micro")
    key_name                     = optional(string)
    associate_public_ip_address  = optional(bool, false)
    iam_instance_profile         = optional(string)
    user_data                    = optional(string)
    root_volume_size             = optional(number, 30)
    root_volume_type             = optional(string, "gp3")
    additional_security_group_ids = optional(list(string), [])
  }))
  default = {}
}

variable "tags" {
  description = "Additional tags applied to all resources."
  type        = map(string)
  default     = {}
}

