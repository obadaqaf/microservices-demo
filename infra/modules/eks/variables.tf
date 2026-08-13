variable "name" {
  description = "EKS cluster name."
  type        = string
}

variable "environment" {
  description = "Environment label applied to the managed nodes."
  type        = string
}

variable "kubernetes_version" {
  description = "Optional Kubernetes version for the EKS control plane."
  type        = string
  default     = null
  nullable    = true
}

variable "cluster_role_arn" {
  description = "IAM role ARN used by the EKS control plane."
  type        = string
}

variable "node_role_arn" {
  description = "IAM role ARN used by the managed node group."
  type        = string
}

variable "vpc_cni_role_arn" {
  description = "IAM role ARN used by the VPC CNI through EKS Pod Identity."
  type        = string
}

variable "ebs_csi_role_arn" {
  description = "IAM role ARN used by the EBS CSI driver through EKS Pod Identity."
  type        = string
}

variable "aws_load_balancer_controller_role_arn" {
  description = "IAM role ARN used by AWS Load Balancer Controller through EKS Pod Identity."
  type        = string
}

variable "external_dns_role_arn" {
  description = "IAM role ARN used by ExternalDNS through EKS Pod Identity."
  type        = string
}

variable "cluster_autoscaler_role_arn" {
  description = "IAM role ARN used by Cluster Autoscaler through EKS Pod Identity."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs used by EKS and its managed nodes."
  type        = list(string)
}

variable "node_instance_types" {
  description = "EC2 instance types available to the managed node group."
  type        = list(string)
}

variable "node_capacity_type" {
  description = "Capacity type for the managed node group."
  type        = string
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "node_capacity_type must be ON_DEMAND or SPOT."
  }
}

variable "node_disk_size_gib" {
  description = "Root volume size for each managed node."
  type        = number
  default     = 20

  validation {
    condition     = var.node_disk_size_gib >= 20
    error_message = "node_disk_size_gib must be at least 20 GiB."
  }
}

variable "node_scaling" {
  description = "Managed node group scaling boundaries."
  type = object({
    min_size     = number
    desired_size = number
    max_size     = number
  })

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
  description = "CIDRs allowed to reach the public EKS API endpoint. Use trusted /32 addresses."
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

variable "control_plane_log_types" {
  description = "EKS control plane log types sent to CloudWatch."
  type        = list(string)
  default     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
}

variable "control_plane_log_retention_days" {
  description = "Retention period for EKS control plane logs."
  type        = number
  default     = 14
}

variable "tags" {
  description = "Tags applied to EKS resources."
  type        = map(string)
  default     = {}
}
