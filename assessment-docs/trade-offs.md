# Trade-offs

## Preserve the tested application baseline

The first AWS deployment uses the locally tested complete manifest. This reduces
simultaneous variables while the infrastructure is established. AWS-specific
Ingress, persistence, availability, and autoscaling changes will follow as
separate, reviewable commits.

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

The assessment environment uses two availability zones and creates one NAT
gateway per zone so private-node egress does not depend on another zone. For an
ad hoc test, `enable_nat_gateway_per_az = false` uses one shared NAT gateway and
lowers cost, at the expense of cross-zone dependency and reduced resilience.

## Worker sizing

The demo uses two burstable `t3a.medium` workers, with `t3.medium` as an
equivalent-capacity fallback. The node group starts at two nodes and can grow to
four. This retains multi-AZ worker redundancy and scaling headroom without the
cost of the general-purpose large instances used in the initial scaffold.

## Stateful demo components

The assessment initially keeps the database and messaging containers in EKS for
application compatibility. This demonstrates repeatable deployment, but the
original single-replica data services are not production-grade high availability.
The final documentation will recommend managed AWS data services after
compatibility and migration testing.
