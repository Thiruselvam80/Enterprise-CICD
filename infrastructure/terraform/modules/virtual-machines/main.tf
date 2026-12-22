locals {
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Module      = "virtual-machines"
    },
    var.tags
  )
}

data "aws_ami" "amazon_linux_2023" {
  count       = var.ami_id == "" ? 1 : 0
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "this" {
  name        = "${var.project_name}-${var.environment}-vm-sg"
  description = "Security group for controlled platform virtual machines"
  vpc_id      = var.vpc_id

  dynamic "ingress" {
    for_each = var.ingress_rules

    content {
      description = ingress.value.description
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
    }
  }

  egress {
    description = "Controlled outbound access"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = var.egress_cidr_blocks
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-vm-sg"
  })
}

resource "aws_instance" "this" {
  for_each = var.instances

  ami                         = var.ami_id != "" ? var.ami_id : data.aws_ami.amazon_linux_2023[0].id
  instance_type               = each.value.instance_type
  subnet_id                   = each.value.subnet_id
  key_name                    = try(each.value.key_name, null)
  associate_public_ip_address = each.value.associate_public_ip_address
  iam_instance_profile        = try(each.value.iam_instance_profile, null)
  user_data                   = try(each.value.user_data, null)
  vpc_security_group_ids      = concat([aws_security_group.this.id], each.value.additional_security_group_ids)
  monitoring                  = true
  ebs_optimized               = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_size = each.value.root_volume_size
    volume_type = each.value.root_volume_type
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-${each.key}"
    Role = each.key
  })
}

