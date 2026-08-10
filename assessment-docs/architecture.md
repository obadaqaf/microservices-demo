# Architecture decisions

## Current baseline

The locally tested deploy/kubernetes/complete-demo.yaml remains the initial
application deployment artifact. AWS-specific changes will be introduced
incrementally after the EKS cluster can run that baseline.

## Target platform

Amazon EKS was selected because Sock Shop already ships as Kubernetes resources.
The target uses a multi-AZ VPC, private managed worker nodes, an internet-facing
Application Load Balancer, EBS-backed storage, and CloudWatch observability.

Detailed diagrams and final service-level decisions will be recorded as each
Terraform module is implemented.
