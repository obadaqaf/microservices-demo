# AWS infrastructure

This directory contains the new Terraform implementation for the Sock Shop
assessment. It intentionally does not reuse the legacy EC2 and kubeadm
configuration under deploy/kubernetes/terraform.

## Layout

- bootstrap creates the private, versioned S3 bucket used for remote state.
- environments/dev composes the reusable modules for the assessment environment.
- modules/network owns VPC, subnet, routing, and NAT resources.
- modules/eks owns EKS, managed nodes, and core add-ons.
- modules/iam owns workload and automation IAM roles.
- modules/observability owns CloudWatch logs, dashboards, and alarms.

## Deployment order

1. Apply bootstrap once using local Terraform state.
2. Copy backend.hcl.example to backend.hcl and set the bucket name.
3. Copy terraform.tfvars.example to terraform.tfvars, replace the example EKS
   endpoint CIDR with a trusted public IP /32, and review the NAT gateway option.
4. Initialize, plan, review, and apply environments/dev.
5. Deploy the unchanged, locally tested complete-demo.yaml.
6. Add AWS-specific application overlays in later commits.

Actual tfvars, backend.hcl, Terraform state, and plan files are local-only.

## Teardown

With a successful apply and complete Terraform state, the environment is
removed in dependency order with one command:

```powershell
terraform -chdir=infra/environments/dev destroy -var-file=terraform.tfvars
```

Terraform deletes workload add-ons, the managed node group, bootstrap add-ons,
the EKS cluster, IAM roles, and networking in reverse creation order. The
bootstrap state bucket remains separate and must only be removed after the
environment has been destroyed.
