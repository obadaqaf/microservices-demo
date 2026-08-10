variable "name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "Optional Kubernetes version for the EKS control plane."
  type        = string
  default     = null
  nullable    = true
}

variable "vpc_id" {
  description = "VPC in which EKS resources are created."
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

variable "node_scaling" {
  description = "Managed node group scaling boundaries."
  type = object({
    min_size     = number
    desired_size = number
    max_size     = number
  })
}

variable "tags" {
  description = "Tags applied to EKS resources."
  type        = map(string)
  default     = {}
}
