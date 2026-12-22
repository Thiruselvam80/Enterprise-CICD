module "networking" {
  source = "../../modules/networking"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
  public_subnets     = var.public_subnets
  private_subnets    = var.private_subnets
  database_subnets   = var.database_subnets
  enable_nat_gateway = true
  tags               = local.common_tags
}

module "kubernetes_cluster" {
  source = "../../modules/kubernetes-cluster"

  project_name             = var.project_name
  environment              = var.environment
  cluster_name             = local.cluster_name
  cluster_version          = var.cluster_version
  subnet_ids               = module.networking.private_subnet_ids
  endpoint_private_access  = true
  endpoint_public_access   = false
  public_access_cidrs      = []
  enable_secrets_encryption = true
  node_groups              = var.node_groups
  tags                     = local.common_tags
}

module "virtual_machines" {
  source = "../../modules/virtual-machines"

  project_name     = var.project_name
  environment      = var.environment
  vpc_id           = module.networking.vpc_id
  ingress_rules    = var.vm_ingress_rules
  instances        = local.vm_instances
  egress_cidr_blocks = ["0.0.0.0/0"]
  tags             = local.common_tags
}

module "load_balancer" {
  source = "../../modules/load-balancer"

  project_name              = var.project_name
  environment               = var.environment
  vpc_id                    = module.networking.vpc_id
  subnet_ids                = module.networking.public_subnet_ids
  internal                  = false
  ingress_cidr_blocks      = var.alb_ingress_cidr_blocks
  certificate_arn           = var.alb_certificate_arn
  enable_deletion_protection = true
  default_target_group_name = "frontend"

  target_groups = {
    frontend = {
      port              = 80
      protocol          = "HTTP"
      target_type       = "ip"
      health_check_path = "/health"
    }
    backend-api = {
      port              = 80
      protocol          = "HTTP"
      target_type       = "ip"
      health_check_path = "/health"
    }
  }

  tags = local.common_tags
}

module "storage" {
  source = "../../modules/storage"

  project_name                   = var.project_name
  environment                    = var.environment
  buckets                        = var.storage_buckets
  enable_efs                     = var.enable_efs
  efs_name                       = "platform-shared"
  vpc_id                         = module.networking.vpc_id
  efs_subnet_ids                 = module.networking.private_subnet_ids
  efs_allowed_security_group_ids = [module.kubernetes_cluster.cluster_security_group_id]
  tags                           = local.common_tags
}

