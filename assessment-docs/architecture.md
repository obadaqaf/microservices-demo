# Architecture decisions

## Application baseline

The locally tested deploy/kubernetes/complete-demo.yaml remains the application
baseline. It has been packaged without changing its core workloads as a Helm
chart, with AWS-specific behavior supplied through a separate values overlay.

## Implemented platform

Amazon EKS was selected because Sock Shop already ships as Kubernetes resources.
The target uses a multi-AZ VPC, private managed worker nodes, an internet-facing
Application Load Balancer, EBS CSI capability, and CloudWatch observability.

The Terraform implementation creates public and private subnets across
two availability zones by default. EKS control-plane access is private plus a
public endpoint restricted to trusted CIDRs. Managed worker nodes run only in
private subnets. Core EKS add-ons and the EBS CSI driver use dedicated IAM roles
through EKS Pod Identity.

Cluster creation follows an explicit bootstrap sequence: control plane, Pod
Identity Agent, VPC CNI, and then managed nodes. Remaining add-ons follow the
healthy node group. Terraform reverses these dependencies during teardown so
the managed node group is removed before the cluster.

Sock Shop is deployed as a single Helm release in the `sock-shop` namespace.
The front end remains a ClusterIP service and an ALB Ingress routes directly to
pod IPs. The AWS Load Balancer Controller runs with two replicas and EKS Pod
Identity. It creates an internet-facing ALB across the two public subnets,
redirects HTTP to HTTPS, and discovers the matching ACM certificate from the
Ingress hostname. ExternalDNS, also using Pod Identity, owns the Route 53 alias
to the ALB. Its IAM permissions are limited to the selected hosted zone.

Terraform uses the Helm provider to own the cluster-wide controller releases,
Metrics Server, and Cluster Autoscaler. Metrics Server supplies resource data to
application HPAs. When HPA-created pods cannot be scheduled, Cluster Autoscaler
uses managed-node-group auto-discovery and changes desired capacity within the
Terraform-defined minimum two and maximum four nodes. Its image minor is derived
from the actual EKS Kubernetes version.

Terraform also installs the AWS-managed CloudWatch Observability EKS add-on
through a dedicated Pod Identity role. Container Insights exports enhanced EKS
metrics and dynamically creates log streams inside Terraform-retained
application, data-plane, host, and performance log groups. Application Signals
auto-instrumentation is disabled for this assessment baseline to avoid mutating
the legacy workloads and generating unnecessary telemetry charges.

The CloudWatch operations dashboard combines worker utilization, node health,
Sock Shop pod count, application-error logs, Kubernetes audit events, and recent
Cluster Autoscaler decisions. Three alarms cover failed nodes, sustained high
worker CPU, and sustained high worker memory. SNS actions remain optional so an
assessment deployment does not create an unconfirmed email subscription.

The Sock Shop release remains outside Terraform so the application can be
installed, upgraded, and removed independently. Before an infrastructure
destroy, the application must be uninstalled while the controllers are still
available to clean up the ALB and application DNS aliases.

The AWS application profile runs the eight stateless services with HPA minimum
two and maximum four replicas. PDBs retain one available replica during
voluntary disruptions, while soft topology constraints prefer distribution
across both availability zones and worker nodes. Stateful demo components stay
single-replica until persistence and service-specific replication are added.

Terraform owns the ACM certificate and DNS validation record, so certificate
renewal is independent of the application release. The application hostname is
`socks.obadaqaf.com`.

Production-grade application persistence is not included in the assessment
baseline and remains a production recommendation.

The editable presentation contains the final architecture diagram, and the
evidence catalogue links the deployed-system screenshots used to validate the
design.
