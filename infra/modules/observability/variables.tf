variable "name" {
  description = "Name prefix for observability resources."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster monitored by CloudWatch."
  type        = string
}

variable "aws_region" {
  description = "AWS Region displayed by CloudWatch dashboard widgets."
  type        = string
}

variable "cloudwatch_observability_role_arn" {
  description = "Pod Identity role used by the CloudWatch agent service account."
  type        = string
}

variable "control_plane_log_group_name" {
  description = "EKS control-plane log group queried by the dashboard."
  type        = string
}

variable "application_namespace" {
  description = "Kubernetes namespace highlighted by the dashboard."
  type        = string
  default     = "sock-shop"
}

variable "log_retention_days" {
  description = "CloudWatch log retention period."
  type        = number
  default     = 14

  validation {
    condition = contains([
      1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180,
      365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653
    ], var.log_retention_days)
    error_message = "log_retention_days must be a retention period supported by CloudWatch Logs."
  }
}

variable "node_cpu_alarm_threshold" {
  description = "Cluster-average node CPU percentage that triggers an alarm."
  type        = number
  default     = 80

  validation {
    condition     = var.node_cpu_alarm_threshold > 0 && var.node_cpu_alarm_threshold <= 100
    error_message = "node_cpu_alarm_threshold must be greater than 0 and at most 100."
  }
}

variable "node_memory_alarm_threshold" {
  description = "Cluster-average node memory percentage that triggers an alarm."
  type        = number
  default     = 85

  validation {
    condition     = var.node_memory_alarm_threshold > 0 && var.node_memory_alarm_threshold <= 100
    error_message = "node_memory_alarm_threshold must be greater than 0 and at most 100."
  }
}

variable "alarm_action_arns" {
  description = "Optional SNS topic ARNs invoked when alarms enter ALARM or return to OK."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to observability resources."
  type        = map(string)
  default     = {}
}
