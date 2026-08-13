# EKS module

Creates the EKS control plane, a private managed node group, control-plane log
retention, core EKS add-ons, EBS CSI, and Pod Identity associations including a
dedicated Cluster Autoscaler identity. Workload deployment remains separate from
cluster provisioning.

Default self-managed add-ons are disabled. The managed Pod Identity Agent and
VPC CNI add-ons are created before the managed node group. This bootstrap order
lets `aws-node` obtain credentials and initialize pod networking while each new
node joins the cluster. CoreDNS, kube-proxy, and EBS CSI are managed after
compute is healthy.
