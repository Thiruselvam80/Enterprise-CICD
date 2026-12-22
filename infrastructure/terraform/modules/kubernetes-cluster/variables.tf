variable "project_name" {
  description = "Project name used in resource names and tags."
  type        = string
}

variable "environment" {
  description = "Environment name such as dev, staging, or prod."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS control plane."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnet IDs used by the EKS control plane and nodes."
  type        = list(string)
}

variable "endpoint_private_access" {
  description = "Whether the Kubernetes API endpoint is reachable privately."
  type        = bool
  default     = true
}

variable "endpoint_public_access" {
  description = "Whether the Kubernetes API endpoint is reachable publicly."
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "CIDR ranges allowed to reach the public Kubernetes API endpoint."
  type        = list(string)
  default     = []
}

variable "enabled_cluster_log_types" {
  description = "EKS control plane log types sent to CloudWatch."
  type        = list(string)
  default     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
}

variable "enable_secrets_encryption" {
  description = "Whether to enable Kubernetes secret encryption with a KMS key."
  type        = bool
  default     = true
}

variable "node_groups" {
  description = "Managed node group definitions."
  type = map(object({
    subnet_ids      = optional(list(string), [])
    instance_types  = optional(list(string), ["t3.large"])
    capacity_type   = optional(string, "ON_DEMAND")
    ami_type        = optional(string, "AL2023_x86_64_STANDARD")
    disk_size       = optional(number, 50)
    desired_size    = optional(number, 3)
    min_size        = optional(number, 3)
    max_size        = optional(number, 6)
    labels          = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = optional(string)
      effect = string
    })), [])
  }))
  default = {}
}

variable "cluster_addons" {
  description = "EKS managed add-ons to install."
  type = map(object({
    version                  = optional(string)
    resolve_conflicts        = optional(string, "OVERWRITE")
    service_account_role_arn = optional(string)
  }))
  default = {
    vpc-cni = {}
    coredns = {}
    kube-proxy = {}
    aws-ebs-csi-driver = {}
  }
}

variable "tags" {
  description = "Additional tags applied to all resources."
  type        = map(string)
  default     = {}
}

