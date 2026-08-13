# AWS infrastructure

This directory contains the Terraform implementation for the Sock Shop
assessment. It intentionally does not reuse the legacy EC2 and kubeadm
configuration under deploy/kubernetes/terraform.

## Layout

- bootstrap creates the private, versioned S3 bucket used for remote state.
- environments/dev composes the reusable modules for the assessment environment.
- modules/network owns VPC, subnet, routing, and NAT resources.
- modules/eks owns EKS, managed nodes, and core add-ons.
- modules/iam owns workload and platform-controller IAM roles.
- modules/dns owns the ACM certificate and its Route 53 validation records.
- modules/observability owns the CloudWatch Observability EKS add-on, Container
  Insights log retention, dashboard, and alarms.

## Deployment order

1. Apply bootstrap once using local Terraform state.
2. Copy backend.hcl.example to backend.hcl and set the bucket name.
3. Keep shared environment settings in the versioned assessment.tfvars.json.
   Copy terraform.tfvars.example to terraform.tfvars and set only the local
   trusted EKS endpoint CIDR and GitHub deployment-role ARN.
4. Initialize, plan, review, and apply environments/dev. Terraform also installs
   the AWS Load Balancer Controller, ExternalDNS, Metrics Server, Cluster
   Autoscaler, and CloudWatch Observability platform components.
5. Separately deploy the application Helm chart with values-aws.yaml to create
   the HTTPS ALB Ingress.

Actual tfvars, backend.hcl, Terraform state, and plan files are local-only.

## Teardown

First uninstall only the independently managed application release as described
in deploy/kubernetes/platform/README.md. This lets the Terraform-managed
controllers delete its ALB, target groups, security groups, and DNS aliases
before EKS is removed.

With those Kubernetes-managed AWS resources gone, create and review a saved
destroy plan, then apply that exact plan:

```powershell
terraform -chdir=infra/environments/dev plan `
  -destroy `
  -var-file=assessment.tfvars.json `
  -out=destroy-environment.tfplan

terraform -chdir=infra/environments/dev apply destroy-environment.tfplan
```

Terraform deletes the platform Helm releases, workload add-ons, managed node
group, bootstrap add-ons, EKS cluster, IAM roles, and networking in reverse
creation order. The bootstrap state bucket remains separate and must only be
removed after the environment has been destroyed.
