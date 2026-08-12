variable "aws_region" {
  description = "AWS Region in which to deploy the assessment environment."
  type        = string
  default     = "eu-west-1"
}

variable "project_name" {
  description = "Short project name used in resource names and tags."
  type        = string
  default     = "sock-shop"
}

variable "environment" {
  description = "Deployment environment name."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "vpc_cidr" {
  description = "IPv4 CIDR used by the EKS VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "availability_zone_count" {
  description = "Number of availability zones used by the VPC."
  type        = number
  default     = 2

  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 3
    error_message = "availability_zone_count must be either 2 or 3."
  }
}

variable "enable_nat_gateway_per_az" {
  description = "Create one NAT gateway per AZ. Disable to use one lower-cost shared NAT gateway."
  type        = bool
  default     = true
}

variable "kubernetes_version" {
  description = "Optional EKS Kubernetes version. Null lets AWS select its default."
  type        = string
  default     = null
  nullable    = true
}

variable "node_instance_types" {
  description = "EC2 instance types available to the managed node group."
  type        = list(string)
  default     = ["t3a.medium", "t3.medium"]
}

variable "node_capacity_type" {
  description = "Capacity type for the EKS managed node group."
  type        = string
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "node_capacity_type must be ON_DEMAND or SPOT."
  }
}

variable "node_disk_size_gib" {
  description = "Root volume size for each EKS managed node."
  type        = number
  default     = 20

  validation {
    condition     = var.node_disk_size_gib >= 20
    error_message = "node_disk_size_gib must be at least 20 GiB."
  }
}

variable "node_scaling" {
  description = "Minimum, desired, and maximum managed node counts."
  type = object({
    min_size     = number
    desired_size = number
    max_size     = number
  })
  default = {
    min_size     = 2
    desired_size = 3
    max_size     = 4
  }

  validation {
    condition = (
      var.node_scaling.min_size >= 1 &&
      var.node_scaling.min_size <= var.node_scaling.desired_size &&
      var.node_scaling.desired_size <= var.node_scaling.max_size
    )
    error_message = "node_scaling must satisfy 1 <= min_size <= desired_size <= max_size."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "Trusted CIDRs allowed to reach the public EKS API endpoint."
  type        = list(string)

  validation {
    condition = (
      length(var.cluster_endpoint_public_access_cidrs) > 0 &&
      alltrue([for cidr in var.cluster_endpoint_public_access_cidrs : can(cidrhost(cidr, 0))]) &&
      !contains(var.cluster_endpoint_public_access_cidrs, "0.0.0.0/0")
    )
    error_message = "Provide valid trusted CIDRs; 0.0.0.0/0 is intentionally not allowed."
  }
}

variable "control_plane_log_retention_days" {
  description = "Retention period for EKS control plane logs in CloudWatch."
  type        = number
  default     = 14
}

variable "container_insights_log_retention_days" {
  description = "Retention period for Container Insights application, data-plane, host, and performance logs."
  type        = number
  default     = 14
}

variable "node_cpu_alarm_threshold" {
  description = "Cluster-average worker CPU percentage that triggers the CloudWatch alarm."
  type        = number
  default     = 80
}

variable "node_memory_alarm_threshold" {
  description = "Cluster-average worker memory percentage that triggers the CloudWatch alarm."
  type        = number
  default     = 85
}

variable "cloudwatch_alarm_action_arns" {
  description = "Optional SNS topic ARNs used for CloudWatch alarm and recovery notifications."
  type        = list(string)
  default     = []
}

variable "application_domain_name" {
  description = "Public hostname used by the Sock Shop HTTPS Ingress."
  type        = string
}

variable "route53_zone_id" {
  description = "ID of the public Route 53 hosted zone containing the application hostname."
  type        = string
}

variable "github_actions_deploy_role_arn" {
  description = "Optional GitHub Actions IAM role granted Kubernetes administrator access for deployment verification."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition = (
      var.github_actions_deploy_role_arn == null ||
      can(regex("^arn:aws:iam::[0-9]{12}:role/.+$", var.github_actions_deploy_role_arn))
    )
    error_message = "github_actions_deploy_role_arn must be null or a valid IAM role ARN."
  }
}

variable "additional_tags" {
  description = "Additional tags applied to environment resources."
  type        = map(string)
  default     = {}
}
