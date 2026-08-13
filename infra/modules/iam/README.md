# IAM module

Creates the EKS control-plane and managed-node roles plus dedicated workload
roles for VPC CNI, EBS CSI, AWS Load Balancer Controller, ExternalDNS, Cluster
Autoscaler, and the CloudWatch Observability add-on. Kubernetes agents use EKS
Pod Identity instead of inheriting broad permissions from the worker-node role.
Cluster Autoscaler may change desired capacity only for Auto Scaling groups
tagged as owned by this EKS cluster.
