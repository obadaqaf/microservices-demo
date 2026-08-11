# AWS infrastructure

This directory contains the new Terraform implementation for the Sock Shop
assessment. It intentionally does not reuse the legacy EC2 and kubeadm
configuration under deploy/kubernetes/terraform.

## Layout

- bootstrap creates the private, versioned S3 bucket used for remote state.
- environments/dev composes the reusable modules for the assessment environment.
- modules/network owns VPC, subnet, routing, and NAT resources.
- modules/eks owns EKS, managed nodes, and core add-ons.
- modules/iam owns workload and platform-controller IAM roles.
- modules/dns owns the ACM certificate and its Route 53 validation records.
- modules/observability owns CloudWatch logs, dashboards, and alarms.

## Deployment order

1. Apply bootstrap once using local Terraform state.
2. Copy backend.hcl.example to backend.hcl and set the bucket name.
3. Copy terraform.tfvars.example to terraform.tfvars. Set the trusted EKS
   endpoint CIDR, application hostname, existing public Route 53 zone ID, and
   review the NAT gateway option.
4. Initialize, plan, review, and apply environments/dev.
5. Install the platform controllers described in
   deploy/kubernetes/platform/README.md.
6. Deploy the Helm chart with values-aws.yaml to create the HTTPS ALB Ingress.

Actual tfvars, backend.hcl, Terraform state, and plan files are local-only.

## Teardown

First uninstall the application and platform Helm releases as described in
deploy/kubernetes/platform/README.md. This lets the controllers delete their
ALB, target groups, security groups, and DNS aliases before EKS is removed.

With those Kubernetes-managed AWS resources gone, the Terraform environment is
removed in dependency order with one command:

```powershell
terraform -chdir=infra/environments/dev destroy -var-file=terraform.tfvars
```

Terraform deletes workload add-ons, the managed node group, bootstrap add-ons,
the EKS cluster, IAM roles, and networking in reverse creation order. The
bootstrap state bucket remains separate and must only be removed after the
environment has been destroyed.
