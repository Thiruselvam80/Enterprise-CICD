locals {
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Module      = "storage"
    },
    var.tags
  )
}

resource "aws_kms_key" "storage" {
  description             = "KMS key for platform storage encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = local.common_tags
}

resource "aws_kms_alias" "storage" {
  name          = "alias/${var.project_name}-${var.environment}-storage"
  target_key_id = aws_kms_key.storage.key_id
}

resource "aws_s3_bucket" "this" {
  for_each = var.buckets

  bucket        = each.value.name
  force_destroy = each.value.force_destroy

  tags = merge(local.common_tags, {
    Name = each.value.name
  })
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id

  versioning_configuration {
    status = var.buckets[each.key].versioning_enabled ? "Enabled" : "Suspended"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.storage.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id

  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.buckets[each.key].noncurrent_expiration_days
    }
  }
}

resource "aws_s3_bucket_logging" "this" {
  for_each = {
    for key, bucket in var.buckets : key => bucket
    if bucket.access_log_bucket != ""
  }

  bucket        = aws_s3_bucket.this[each.key].id
  target_bucket = each.value.access_log_bucket
  target_prefix = each.value.access_log_prefix
}

resource "aws_security_group" "efs" {
  count = var.enable_efs ? 1 : 0

  name        = "${var.project_name}-${var.environment}-${var.efs_name}-efs-sg"
  description = "Security group for encrypted EFS"
  vpc_id      = var.vpc_id

  dynamic "ingress" {
    for_each = toset(var.efs_allowed_security_group_ids)

    content {
      description     = "NFS from approved security group"
      from_port       = 2049
      to_port         = 2049
      protocol        = "tcp"
      security_groups = [ingress.value]
    }
  }

  egress {
    description = "Outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-${var.efs_name}-efs-sg"
  })
}

resource "aws_efs_file_system" "this" {
  count = var.enable_efs ? 1 : 0

  creation_token   = "${var.project_name}-${var.environment}-${var.efs_name}"
  encrypted        = true
  kms_key_id       = aws_kms_key.storage.arn
  performance_mode = "generalPurpose"
  throughput_mode  = "elastic"

  lifecycle_policy {
    transition_to_ia = "AFTER_30_DAYS"
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-${var.efs_name}"
  })
}

resource "aws_efs_mount_target" "this" {
  # Subnet IDs may not be known until apply; indices are known at plan time.
  for_each = var.enable_efs ? { for i, subnet in var.efs_subnet_ids : i => subnet } : {}

  file_system_id  = aws_efs_file_system.this[0].id
  subnet_id       = each.value
  security_groups = [aws_security_group.efs[0].id]
}
