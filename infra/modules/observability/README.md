# Observability module

Configures the AWS-supported CloudWatch Observability EKS add-on, Container
Insights log retention, alarms, and an operations dashboard.

The add-on uses EKS Pod Identity and the dedicated IAM role supplied by the IAM
module. It installs the CloudWatch agent and log collector in the
`amazon-cloudwatch` namespace. Application Signals auto-monitoring is disabled
so this baseline does not inject instrumentation into application pods or incur
Application Signals charges.

Terraform creates these log groups with finite retention before installing the
add-on:

- `/aws/containerinsights/<cluster>/application`
- `/aws/containerinsights/<cluster>/dataplane`
- `/aws/containerinsights/<cluster>/host`
- `/aws/containerinsights/<cluster>/performance`

The collector creates log streams dynamically as nodes and pods emit logs.
Terraform intentionally does not declare individual streams because their names
and lifetimes follow ephemeral Kubernetes resources.

The dashboard shows cluster-wide node CPU and memory utilization, node health,
Sock Shop pod count, recent application errors, and recent Kubernetes audit
events. Alarms cover failed nodes, high node CPU, and high node memory. Alarm
notifications are optional: pass SNS topic ARNs through `alarm_action_arns`.

## Verification

After the environment and application are deployed:

```powershell
kubectl get pods --namespace amazon-cloudwatch

aws eks describe-addon `
  --region eu-west-1 `
  --cluster-name sock-shop-dev `
  --addon-name amazon-cloudwatch-observability

aws logs describe-log-groups `
  --region eu-west-1 `
  --log-group-name-prefix /aws/containerinsights/sock-shop-dev

aws cloudwatch describe-alarms `
  --region eu-west-1 `
  --alarm-name-prefix sock-shop-dev
```

Use the `cloudwatch_dashboard_url` environment output to open the dashboard.
Allow several minutes after application deployment for log streams and
Container Insights observations to appear.
