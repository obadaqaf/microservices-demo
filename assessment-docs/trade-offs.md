# Trade-offs

## Preserve the tested application baseline

The implementation began with the locally tested complete manifest. This
reduced simultaneous variables while the infrastructure was established.
AWS-specific Ingress, availability, and autoscaling behavior was then added in
separate, reviewable changes. Production persistence remains deliberately out
of scope for the legacy data tier.

## ALB Ingress instead of a LoadBalancer Service

The front end stays a ClusterIP service behind an ALB Ingress. This matches the
HTTP application, centralizes TLS termination and redirect behavior, and allows
future services to share an ALB through additional routing rules. A Service of
type LoadBalancer would provision a separate L4 load balancer and would not
provide host/path routing.

The controller and ExternalDNS remain Helm releases because they are Kubernetes
platform components, but Terraform owns those releases alongside their AWS
permissions and Pod Identity associations. ACM and certificate-validation DNS
records are also Terraform-managed. The application stays in an independent
Helm release so application upgrades do not modify infrastructure state.

## NAT gateway availability and cost

The assessment environment uses two availability zones and one shared NAT
gateway because `enable_nat_gateway_per_az = false`. This lowers demo cost at
the expense of a cross-zone dependency and reduced egress resilience. Production
can set the option to `true` to create one NAT gateway per zone.

## Worker sizing

The demo uses three burstable `t3a.medium` workers, with `t3.medium` as an
equivalent-capacity fallback. Two workers provide only 34 pod slots, while the
HA application and platform controllers require 39 at steady state. Three
medium workers are less expensive than two large workers, retain multi-AZ
redundancy, and leave rollout headroom. The node group minimum remains two and
its maximum remains four as hard boundaries for Cluster Autoscaler.

## Stateful demo components

The assessment keeps the database and messaging containers in EKS for
application compatibility. This demonstrates repeatable deployment, but the
original single-replica data services are not production-grade high
availability. Production should use validated managed AWS data services or
properly replicated, persistent Kubernetes workloads after compatibility and
migration testing.

## Pod availability and scaling

Only stateless application services receive multiple replicas, PDBs, topology
spreading, and HPAs. The topology constraints use `ScheduleAnyway`, preferring
zone and node diversity without making recovery impossible when the small demo
cluster has constrained capacity. PDBs protect voluntary disruptions but do not
guarantee availability during involuntary node or zone failures.

HPA scales from two to four replicas using CPU data from Metrics Server. Memory
scaling remains opt-in because several legacy services exceed an 80% memory
utilization target while idle and would scale unnecessarily. Cluster Autoscaler
watches pods that cannot be scheduled and adjusts only the managed node group's
desired size between Terraform's minimum two and maximum four nodes. A dedicated
Pod Identity role restricts scale actions to Auto Scaling groups tagged as owned
by this cluster. The assessment uses five-minute scale-down timings for a
controlled demonstration; production timing should be tuned from workload
behavior.

The legacy databases and RabbitMQ still use ephemeral storage. Their AWS pod
templates are marked unsafe for voluntary Cluster Autoscaler eviction, which is
a useful demo safeguard but can reduce scale-down opportunities and is not a
durability mechanism. Production should use persistent or managed data services
and disruption-aware StatefulSets instead of depending on this annotation.

## CloudWatch observability scope and cost

The AWS-managed CloudWatch Observability EKS add-on is used instead of operating
a separate Prometheus, Elasticsearch, and Grafana stack for this assessment. It
provides managed Container Insights metrics and centralized application,
data-plane, host, performance, and control-plane logs with fewer platform
components to maintain.

Container Insights and CloudWatch Logs are usage-priced, so all log groups use
14-day retention by default and accelerated-compute metrics are disabled on the
general-purpose node group. Application Signals auto-monitoring is also disabled
because it would mutate supported application pods and generate request-based
telemetry charges. The trade-off is that this baseline provides infrastructure
and log observability but not distributed tracing or application-level service
maps.

CloudWatch alarms exist even when no notification action is configured. SNS
topic ARNs can be supplied later; keeping them optional avoids creating an email
subscription that remains `PendingConfirmation` during automated deployment.
