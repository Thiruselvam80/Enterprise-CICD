output "kms_key_arn" {
  description = "KMS key ARN used for storage encryption."
  value       = aws_kms_key.storage.arn
}

output "bucket_names" {
  description = "S3 bucket names keyed by logical bucket name."
  value       = { for name, bucket in aws_s3_bucket.this : name => bucket.id }
}

output "bucket_arns" {
  description = "S3 bucket ARNs keyed by logical bucket name."
  value       = { for name, bucket in aws_s3_bucket.this : name => bucket.arn }
}

output "efs_file_system_id" {
  description = "EFS file system ID."
  value       = try(aws_efs_file_system.this[0].id, null)
}

output "efs_security_group_id" {
  description = "EFS security group ID."
  value       = try(aws_security_group.efs[0].id, null)
}

output "efs_mount_target_ids" {
  description = "EFS mount target IDs."
  value       = [for mount_target in aws_efs_mount_target.this : mount_target.id]
}

