variable "aws_region" {
  description = "AWS Region in which to deploy the assessment environment."
  type        = string
  default     = "eu-central-1"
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
  default     = 3

  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 3
    error_message = "availability_zone_count must be either 2 or 3."
  }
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
  default     = ["m6i.large", "m6a.large", "m5.large"]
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
    max_size     = 6
  }
}

variable "additional_tags" {
  description = "Additional tags applied to environment resources."
  type        = map(string)
  default     = {}
}
