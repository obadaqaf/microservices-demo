output "addon_name" {
  description = "Name of the installed CloudWatch Observability EKS add-on."
  value       = aws_eks_addon.cloudwatch_observability.addon_name
}

output "dashboard_name" {
  description = "Name of the CloudWatch operations dashboard."
  value       = aws_cloudwatch_dashboard.this.dashboard_name
}

output "dashboard_url" {
  description = "AWS console URL for the CloudWatch operations dashboard."
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.this.dashboard_name}"
}

output "container_insights_log_group_names" {
  description = "CloudWatch log groups receiving EKS container and performance data."
  value       = sort([for log_group in aws_cloudwatch_log_group.container_insights : log_group.name])
}

output "alarm_names" {
  description = "CloudWatch alarms created for the EKS cluster."
  value       = sort([for alarm in aws_cloudwatch_metric_alarm.this : alarm.alarm_name])
}
