# Trade-offs

## Preserve the tested application baseline

The first AWS deployment uses the locally tested complete manifest. This reduces
simultaneous variables while the infrastructure is established. AWS-specific
Ingress, persistence, availability, and autoscaling changes will follow as
separate, reviewable commits.

## Stateful demo components

The assessment initially keeps the database and messaging containers in EKS for
application compatibility. This demonstrates repeatable deployment, but the
original single-replica data services are not production-grade high availability.
The final documentation will recommend managed AWS data services after
compatibility and migration testing.
