output "name_prefix" {
  description = "Prefix that will be applied to environment resources."
  value       = local.name_prefix
}

output "availability_zones" {
  description = "Availability zones selected for the environment."
  value       = local.availability_zones
}

output "vpc_id" {
  description = "ID of the VPC created for EKS."
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets used by EKS."
  value       = module.network.private_subnet_ids
}

output "cluster_name" {
  description = "Name of the EKS cluster."
  value       = module.eks.cluster_name
}

output "cluster_version" {
  description = "Kubernetes minor version running on EKS."
  value       = module.eks.cluster_version
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint."
  value       = module.eks.cluster_endpoint
}

output "configure_kubectl_command" {
  description = "Command that configures kubectl for the EKS cluster."
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "application_domain_name" {
  description = "HTTPS hostname for Sock Shop."
  value       = module.dns.domain_name
}

output "acm_certificate_arn" {
  description = "ARN of the validated ACM certificate used by the ALB."
  value       = module.dns.certificate_arn
}

output "cloudwatch_dashboard_name" {
  description = "Name of the CloudWatch EKS operations dashboard."
  value       = module.observability.dashboard_name
}

output "cloudwatch_dashboard_url" {
  description = "AWS console URL for the CloudWatch EKS operations dashboard."
  value       = module.observability.dashboard_url
}

output "container_insights_log_group_names" {
  description = "CloudWatch log groups receiving container and performance data."
  value       = module.observability.container_insights_log_group_names
}

output "cloudwatch_alarm_names" {
  description = "CloudWatch alarms monitoring EKS health and resource utilization."
  value       = module.observability.alarm_names
}
