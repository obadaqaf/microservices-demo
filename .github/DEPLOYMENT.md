# GitHub Actions validation and dev deployment

The repository has two intentionally separate workflows:

- `Validate` runs on pull requests, pushes to `master` and
  `assessment/aws-eks`, and on demand. It does not receive AWS credentials.
- `Deploy dev` runs only through `workflow_dispatch`. It can create a saved
  Terraform plan without changing AWS, or apply that exact plan and then
  deploy the application as a separate Helm release.

There is deliberately no automatic destroy workflow. Destroying the EKS
environment is a high-impact operation and remains an explicit local action.

## One-time AWS bootstrap

The bootstrap stack owns the remote-state bucket, the GitHub OIDC provider,
and the dedicated deployment role. Run this once from a trusted workstation:

```powershell
terraform -chdir="infra/bootstrap" init
terraform -chdir="infra/bootstrap" fmt -check
terraform -chdir="infra/bootstrap" validate
terraform -chdir="infra/bootstrap" plan `
  -var="state_bucket_name=sock-shop-assessment-tfstate-303701992430-eu-west-1" `
  -out="github-actions-bootstrap.tfplan"
terraform -chdir="infra/bootstrap" apply "github-actions-bootstrap.tfplan"
terraform -chdir="infra/bootstrap" output github_actions_deploy_role_arn
```

No AWS access key is stored in GitHub. The role trust policy accepts only the
OIDC subject below:

```text
repo:obadaqaf@50322336/microservices-demo@1329617813:environment:dev
```

GitHub repositories created after July 15, 2026 use immutable owner and
repository IDs in the default OIDC subject. Keeping those IDs in Terraform
prevents repository renames or recycled names from inheriting this trust.

The deployment policy grants the AWS services Terraform needs, access only to
the dev state object, and IAM management only for `sock-shop-dev-*` roles and
policies. The environment Terraform also creates an EKS access entry for this
role so that post-apply `kubectl` and Helm checks work even when the cluster was
originally created from a local administrator session.

## GitHub environment

The workflow references the `dev` environment so its name is included in the
GitHub OIDC subject and the AWS trust policy. No required-reviewer protection
is configured for this assessment; `workflow_dispatch`, the explicit
`plan`/`apply` choice, and deployment concurrency are the operational guards.
GitHub creates the environment when the workflow first references it.

The repository's account, region, state location, hosted-zone ID, and domain
are non-secret assessment configuration and are versioned in the deployment
workflow. The workflow contains no long-lived credentials or secrets.

## Run the pipeline

1. Push this branch to GitHub and open the **Actions** tab.
2. Run **Validate** and confirm all four jobs pass.
3. Run **Deploy dev** with `operation=plan` first.
4. Review the plan in the job log and workflow summary.
5. Run **Deploy dev** again with `operation=apply`.

`admin_cidrs` must be a JSON array. It keeps trusted workstation addresses in
the EKS public endpoint allowlist. The workflow discovers its own ephemeral
runner IP and adds it only for that run. Update the default value when your
public IP changes; never use `0.0.0.0/0`.

The apply path performs the following sequence:

1. assumes the AWS role with a short-lived GitHub OIDC token;
2. initializes the S3 backend and creates a saved Terraform plan;
3. applies that exact plan;
4. waits for EKS nodes and platform controllers;
5. upgrades or installs the Sock Shop Helm release with rollback on failure;
6. checks Deployments, HPAs, PDBs, ALB assignment, HTTPS, alarms, and the
   CloudWatch dashboard;
7. publishes application and dashboard links in the workflow summary.

The input file `infra/environments/dev/assessment.tfvars.json` is checked in
because it contains only non-sensitive, reproducible assessment settings. The
runner CIDR and deployment-role ARN are injected at runtime.

If `sock-shop-dev` already exists and was created by a local AWS identity, add
the deployment role's EKS access entry once from that same local identity
before the first GitHub deployment. A new cluster created by the workflow does
not need this migration. After applying the bootstrap stack, run:

```powershell
terraform -chdir="infra/environments/dev" plan `
  -var-file="terraform.tfvars" `
  -target='aws_eks_access_entry.github_actions["github_actions"]' `
  -target='aws_eks_access_policy_association.github_actions_cluster_admin["github_actions"]' `
  -out="github-actions-access.tfplan"
terraform -chdir="infra/environments/dev" apply "github-actions-access.tfplan"
```

The local ignored `terraform.tfvars` should retain
`github_actions_deploy_role_arn` so later local plans do not remove the access
entry. Targeting is limited to this one-time migration; normal deployments use
complete saved plans.

## Local destroy remains explicit

Uninstall the application first so the AWS Load Balancer Controller can remove
the ALB, then destroy the Terraform environment:

```powershell
aws eks update-kubeconfig --region eu-west-1 --name sock-shop-dev
helm uninstall sock-shop --namespace sock-shop --wait
kubectl delete namespace sock-shop --ignore-not-found=true

terraform -chdir="infra/environments/dev" init `
  -reconfigure `
  -backend-config="backend.hcl"
terraform -chdir="infra/environments/dev" plan `
  -destroy `
  -var-file="terraform.tfvars" `
  -out="destroy-environment.tfplan"
terraform -chdir="infra/environments/dev" apply "destroy-environment.tfplan"
```

Keep the bootstrap stack until every environment using the state bucket and
GitHub role has been removed.
