# Architecture decisions

## Current baseline

The locally tested deploy/kubernetes/complete-demo.yaml remains the initial
application deployment artifact. AWS-specific changes will be introduced
incrementally after the EKS cluster can run that baseline.

## Target platform

Amazon EKS was selected because Sock Shop already ships as Kubernetes resources.
The target uses a multi-AZ VPC, private managed worker nodes, an internet-facing
Application Load Balancer, EBS-backed storage, and CloudWatch observability.

The current Terraform implementation creates public and private subnets across
two availability zones by default. EKS control-plane access is private plus a
public endpoint restricted to trusted CIDRs. Managed worker nodes run only in
private subnets. Core EKS add-ons and the EBS CSI driver use dedicated IAM roles
through EKS Pod Identity.

Cluster creation follows an explicit bootstrap sequence: control plane, Pod
Identity Agent, VPC CNI, and then managed nodes. Remaining add-ons follow the
healthy node group. Terraform reverses these dependencies during teardown so
the managed node group is removed before the cluster.

Sock Shop is deployed as a single Helm release in the `sock-shop` namespace.
The first release mirrors the locally tested manifest and uses a ClusterIP front
end accessed by port-forwarding. Public ALB Ingress, persistence, replica
distribution, and autoscaling are layered onto the chart in later steps.

Detailed diagrams and final service-level decisions will be recorded as each
Terraform module is implemented.
