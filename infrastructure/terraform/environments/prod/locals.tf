locals {
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      Owner       = var.owner
      CostCenter  = var.cost_center
      ManagedBy   = "terraform"
    },
    var.tags
  )

  cluster_name = "${var.project_name}-${var.environment}"

  vm_instances = {
    for name, instance in var.vm_instances : name => merge(instance, {
      subnet_id = module.networking.private_subnets_by_name[instance.subnet_name]
    })
  }
}

