output "vpc_id" {
  description = "Production VPC ID."
  value       = module.networking.vpc_id
}

output "public_subnet_ids" {
  description = "Production public subnet IDs."
  value       = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Production private subnet IDs."
  value       = module.networking.private_subnet_ids
}

output "cluster_name" {
  description = "Production EKS cluster name."
  value       = module.kubernetes_cluster.cluster_name
}

output "cluster_endpoint" {
  description = "Production EKS cluster endpoint."
  value       = module.kubernetes_cluster.cluster_endpoint
}

output "cluster_oidc_issuer_url" {
  description = "Production EKS OIDC issuer URL."
  value       = module.kubernetes_cluster.cluster_oidc_issuer_url
}

output "load_balancer_dns_name" {
  description = "Production load balancer DNS name."
  value       = module.load_balancer.load_balancer_dns_name
}

output "storage_bucket_names" {
  description = "Production storage bucket names."
  value       = module.storage.bucket_names
}

output "efs_file_system_id" {
  description = "Production EFS file system ID."
  value       = module.storage.efs_file_system_id
}

