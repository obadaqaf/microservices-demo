variable "name" {
  description = "Name prefix for observability resources."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster monitored by CloudWatch."
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch log retention period."
  type        = number
  default     = 14
}

variable "tags" {
  description = "Tags applied to observability resources."
  type        = map(string)
  default     = {}
}
