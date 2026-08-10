# Trade-offs

## Preserve the tested application baseline

The first AWS deployment uses the locally tested complete manifest. This reduces
simultaneous variables while the infrastructure is established. AWS-specific
Ingress, persistence, availability, and autoscaling changes will follow as
separate, reviewable commits.

## NAT gateway availability and cost

The default creates one NAT gateway per availability zone so private-node
egress does not depend on another zone. For a short-lived assessment environment,
`enable_nat_gateway_per_az = false` uses one shared NAT gateway and lowers cost,
at the expense of cross-zone dependency and reduced resilience.

## Stateful demo components

The assessment initially keeps the database and messaging containers in EKS for
application compatibility. This demonstrates repeatable deployment, but the
original single-replica data services are not production-grade high availability.
The final documentation will recommend managed AWS data services after
compatibility and migration testing.
