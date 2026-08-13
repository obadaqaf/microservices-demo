locals {
  container_insights_log_groups = toset([
    "application",
    "dataplane",
    "host",
    "performance"
  ])

  alarms = {
    failed_nodes = {
      description         = "One or more EKS worker nodes are unhealthy."
      metric_name         = "cluster_failed_node_count"
      comparison_operator = "GreaterThanThreshold"
      threshold           = 0
      statistic           = "Maximum"
      evaluation_periods  = 2
    }
    high_node_cpu = {
      description         = "Average EKS worker-node CPU utilization is high."
      metric_name         = "node_cpu_utilization"
      comparison_operator = "GreaterThanOrEqualToThreshold"
      threshold           = var.node_cpu_alarm_threshold
      statistic           = "Average"
      evaluation_periods  = 3
    }
    high_node_memory = {
      description         = "Average EKS worker-node memory utilization is high."
      metric_name         = "node_memory_utilization"
      comparison_operator = "GreaterThanOrEqualToThreshold"
      threshold           = var.node_memory_alarm_threshold
      statistic           = "Average"
      evaluation_periods  = 3
    }
  }
}

resource "aws_cloudwatch_log_group" "container_insights" {
  for_each = local.container_insights_log_groups

  name              = "/aws/containerinsights/${var.cluster_name}/${each.key}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_eks_addon" "cloudwatch_observability" {
  cluster_name = var.cluster_name
  addon_name   = "amazon-cloudwatch-observability"

  pod_identity_association {
    role_arn        = var.cloudwatch_observability_role_arn
    service_account = "cloudwatch-agent"
  }

  # Keep the assessment focused on infrastructure metrics and logs. Application
  # Signals auto-instrumentation is intentionally disabled to avoid mutating
  # application pods and generating additional telemetry charges.
  configuration_values = jsonencode({
    agent = {
      config = {
        logs = {
          metrics_collected = {
            kubernetes = {
              accelerated_compute_metrics = false
              enhanced_container_insights = true
            }
          }
        }
      }
    }
    containerLogs = {
      enabled = true
    }
    manager = {
      applicationSignals = {
        autoMonitor = {
          monitorAllServices = false
        }
      }
    }
  })

  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  preserve                    = false
  tags                        = var.tags

  depends_on = [aws_cloudwatch_log_group.container_insights]
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarms

  alarm_name          = "${var.name}-${replace(each.key, "_", "-")}"
  alarm_description   = each.value.description
  comparison_operator = each.value.comparison_operator
  evaluation_periods  = each.value.evaluation_periods
  threshold           = each.value.threshold
  metric_name         = each.value.metric_name
  namespace           = "ContainerInsights"
  period              = 300
  statistic           = each.value.statistic
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.cluster_name
  }

  alarm_actions = var.alarm_action_arns
  ok_actions    = var.alarm_action_arns
  tags          = var.tags

  depends_on = [aws_eks_addon.cloudwatch_observability]
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = "${var.name}-overview"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 2
        properties = {
          markdown = "# ${var.cluster_name} observability\nContainer Insights metrics, EKS health alarms, and recent CloudWatch logs."
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 2
        width  = 12
        height = 6
        properties = {
          title  = "Worker utilization"
          region = var.aws_region
          view   = "timeSeries"
          period = 300
          stat   = "Average"
          yAxis = {
            left = {
              min = 0
              max = 100
            }
          }
          metrics = [
            ["ContainerInsights", "node_cpu_utilization", "ClusterName", var.cluster_name, { label = "CPU %" }],
            [".", "node_memory_utilization", ".", ".", { label = "Memory %" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 2
        width  = 12
        height = 6
        properties = {
          title  = "Cluster health and capacity"
          region = var.aws_region
          view   = "timeSeries"
          period = 300
          stat   = "Maximum"
          metrics = [
            ["ContainerInsights", "cluster_node_count", "ClusterName", var.cluster_name, { label = "Nodes" }],
            [".", "cluster_failed_node_count", ".", ".", { label = "Failed nodes" }],
            [".", "namespace_number_of_running_pods", "Namespace", var.application_namespace, "ClusterName", var.cluster_name, { label = "${var.application_namespace} running pods" }]
          ]
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 8
        width  = 12
        height = 8
        properties = {
          title  = "Recent application errors"
          region = var.aws_region
          view   = "table"
          query  = "SOURCE '${aws_cloudwatch_log_group.container_insights["application"].name}' | fields @timestamp, kubernetes.pod_name, log | filter kubernetes.namespace_name = '${var.application_namespace}' and log like /ERROR|Error|Exception|FATAL|Fatal|panic/ | sort @timestamp desc | limit 50"
        }
      },
      {
        type   = "log"
        x      = 12
        y      = 8
        width  = 12
        height = 8
        properties = {
          title  = "Recent Kubernetes audit events"
          region = var.aws_region
          view   = "table"
          query  = "SOURCE '${var.control_plane_log_group_name}' | fields @timestamp, @message | filter @logStream like /kube-apiserver-audit/ | sort @timestamp desc | limit 50"
        }
      },
      {
        type   = "alarm"
        x      = 0
        y      = 22
        width  = 24
        height = 6
        properties = {
          title  = "EKS alarm status"
          alarms = sort([for alarm in aws_cloudwatch_metric_alarm.this : alarm.arn])
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 16
        width  = 24
        height = 6
        properties = {
          title  = "Recent Cluster Autoscaler decisions"
          region = var.aws_region
          view   = "table"
          query  = "SOURCE '${aws_cloudwatch_log_group.container_insights["application"].name}' | fields @timestamp, log | filter kubernetes.namespace_name = 'kube-system' and kubernetes.pod_name like /cluster-autoscaler/ and log like /scale.up|scale.down|ScaleUp|ScaleDown|unschedulable|unneeded/ | sort @timestamp desc | limit 50"
        }
      }
    ]
  })

  depends_on = [aws_eks_addon.cloudwatch_observability]
}
