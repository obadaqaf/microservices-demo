data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name_prefix = join("-", [var.project_name, var.environment])
  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    var.availability_zone_count
  )

  common_tags = merge(
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = var.project_name
    },
    var.additional_tags
  )
}

module "network" {
  source = "../../modules/network"

  name                      = local.name_prefix
  vpc_cidr                  = var.vpc_cidr
  availability_zones        = local.availability_zones
  enable_nat_gateway_per_az = var.enable_nat_gateway_per_az
  tags                      = local.common_tags
}

module "iam" {
  source = "../../modules/iam"

  name            = local.name_prefix
  route53_zone_id = var.route53_zone_id
  tags            = local.common_tags
}

module "eks" {
  source = "../../modules/eks"

  name                                  = local.name_prefix
  environment                           = var.environment
  kubernetes_version                    = var.kubernetes_version
  private_subnet_ids                    = module.network.private_subnet_ids
  cluster_role_arn                      = module.iam.cluster_role_arn
  node_role_arn                         = module.iam.node_role_arn
  vpc_cni_role_arn                      = module.iam.vpc_cni_role_arn
  ebs_csi_role_arn                      = module.iam.ebs_csi_role_arn
  aws_load_balancer_controller_role_arn = module.iam.aws_load_balancer_controller_role_arn
  external_dns_role_arn                 = module.iam.external_dns_role_arn
  node_instance_types                   = var.node_instance_types
  node_capacity_type                    = var.node_capacity_type
  node_disk_size_gib                    = var.node_disk_size_gib
  node_scaling                          = var.node_scaling
  cluster_endpoint_public_access_cidrs  = var.cluster_endpoint_public_access_cidrs
  control_plane_log_retention_days      = var.control_plane_log_retention_days
  tags                                  = local.common_tags
}

module "dns" {
  source = "../../modules/dns"

  domain_name     = var.application_domain_name
  route53_zone_id = var.route53_zone_id
  tags            = local.common_tags
}
