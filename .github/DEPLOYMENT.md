# GitHub Actions validation and dev deployment

The repository has three separate workflows:

- `Validate` checks Terraform formatting and validation, Helm rendering,
  Kubernetes schemas, configuration security, and workflow syntax. It receives
  no AWS credentials.
- `Deploy infrastructure dev` plans or applies the Terraform-owned AWS and EKS
  platform resources, including Cluster Autoscaler. It never deploys the Sock
  Shop application release.
- `Deploy application dev` upgrades the independently managed `sock-shop` Helm
  release. It never runs Terraform.

Both deployment workflows are manual and share one concurrency group, so an
infrastructure operation and an application deployment cannot overlap. There
is deliberately no automatic destroy workflow.

## One-time AWS bootstrap

The bootstrap stack owns the remote-state bucket, GitHub OIDC provider, and
dedicated deployment role. Run it once from a trusted workstation:

```powershell
terraform -chdir="infra/bootstrap" init
terraform -chdir="infra/bootstrap" fmt -check
terraform -chdir="infra/bootstrap" validate
terraform -chdir="infra/bootstrap" plan `
  -var="state_bucket_name=sock-shop-assessment-tfstate-303701992430-eu-west-1" `
  -out="github-actions-bootstrap.tfplan"
terraform -chdir="infra/bootstrap" apply "github-actions-bootstrap.tfplan"
```

No AWS access key is stored in GitHub. The deployment role trusts only the
immutable GitHub environment subject:

```text
repo:obadaqaf@50322336/microservices-demo@1329617813:environment:dev
```

The environment stack creates an EKS access entry with cluster administrator
access for the deployment role. This permits Terraform to read its platform
Helm releases and permits the application workflow to deploy into EKS.

## EKS runner connectivity

GitHub-hosted runners have ephemeral public IP addresses. At the beginning of
each deployment workflow, the current runner `/32` is temporarily added to the
EKS public endpoint allowlist. The workflow waits for EKS, verifies Kubernetes
authorization, performs its work, and restores `admin_cidrs` in an `always()`
cleanup step. The endpoint is never opened to `0.0.0.0/0`.

This temporary access happens before Terraform refresh. Without it, Terraform's
Helm provider cannot reliably see existing releases and may incorrectly propose
creating them again.

## Canonical Terraform inputs

`infra/environments/dev/assessment.tfvars.json` is the versioned source of
truth for shared, non-sensitive environment settings. The ignored
`terraform.tfvars` contains only workstation-specific overrides:

```hcl
cluster_endpoint_public_access_cidrs = ["YOUR.PUBLIC.IP/32"]
github_actions_deploy_role_arn = "arn:aws:iam::303701992430:role/sock-shop-github-actions-deploy"
```

Use both locally by explicitly passing the canonical file; Terraform loads the
local overrides automatically:

```powershell
terraform -chdir="infra/environments/dev" plan `
  -var-file="assessment.tfvars.json" `
  -out="dev.tfplan"
```

The first infrastructure apply after adopting the canonical file may contain
in-place tag updates from `Owner=replace-me` to `Owner=Obada`. That is a
one-time normalization of existing resources, not application/HPA work.

## Run the workflows

For infrastructure changes:

1. Run `Validate`.
2. Run `Deploy infrastructure dev` with `operation=plan`.
3. Review the Terraform summary and confirm no unexpected creates or destroys.
4. Run it again with `operation=apply`.

After an infrastructure apply, the workflow verifies that Cluster Autoscaler
is rolled out. You can also inspect it manually:

```powershell
kubectl get deployment -n kube-system cluster-autoscaler
kubectl logs -n kube-system deployment/cluster-autoscaler --tail=100
aws eks describe-nodegroup --region eu-west-1 --cluster-name sock-shop-dev `
  --nodegroup-name sock-shop-dev-system `
  --query "nodegroup.scalingConfig"
```

The managed node group starts at three nodes and can move only within the
Terraform-owned two-to-four-node boundary. HPA creates or removes application
pods; Cluster Autoscaler changes nodes only when pods are unschedulable or a
node remains unnecessary. Therefore an HPA event does not guarantee a node
scale-up if its new pods still fit on existing capacity.

For application changes such as images, replicas, HPA limits, PDBs, or topology
spreading:

1. Run `Validate`.
2. Run `Deploy application dev`.
3. Confirm the Helm test, Kubernetes rollout, ALB hostname, and HTTPS check.

An HPA-only change does not and should not appear in a Terraform plan.

## Local destroy remains explicit

Uninstall the independent application first so the AWS Load Balancer Controller
can remove its ALB and related AWS resources. Then destroy the environment:

```powershell
aws eks update-kubeconfig --region eu-west-1 --name sock-shop-dev
helm uninstall sock-shop --namespace sock-shop --wait
kubectl delete namespace sock-shop --ignore-not-found=true

terraform -chdir="infra/environments/dev" init `
  -reconfigure `
  -backend-config="backend.hcl"
terraform -chdir="infra/environments/dev" plan `
  -destroy `
  -var-file="assessment.tfvars.json" `
  -out="destroy-environment.tfplan"
terraform -chdir="infra/environments/dev" apply "destroy-environment.tfplan"
```

Keep the bootstrap stack until every environment using its state bucket and
GitHub role has been removed. Cluster Autoscaler, its Pod Identity association,
IAM role, policy, and ASG discovery tags are part of the environment state and
are removed by the environment destroy.
