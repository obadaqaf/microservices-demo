# Sock Shop on AWS EKS — DevOps assessment

This fork turns the locally tested Weaveworks Sock Shop demo into a repeatable,
cost-conscious AWS deployment. Terraform provisions the AWS/EKS platform,
Helm releases the application independently, and GitHub Actions validates and
deploys both lifecycles using short-lived AWS credentials through GitHub OIDC.

The assessment environment was deployed and exercised in `eu-west-1`, evidence
was captured, and the environment was then destroyed to stop cloud costs. The
code, workflows, evidence, and editable presentation remain reproducible from
this branch.

![Sock Shop served over HTTPS](assessment-docs/evidence/working_app.png)

## Delivered solution

- Multi-AZ VPC with public ALB subnets and private EKS worker subnets.
- Amazon EKS managed node group across two availability zones.
- Cost-aware `t3a.medium`/`t3.medium` workers, initially three nodes, bounded
  between two and four by Cluster Autoscaler.
- HTTPS through Route 53, ACM, AWS Load Balancer Controller, ALB Ingress, and a
  front-end `ClusterIP` Service.
- Independent Sock Shop Helm release with two stateless replicas, Pod
  Disruption Budgets, topology spreading, and CPU HPAs scaling from two to
  three replicas.
- EKS Pod Identity for the VPC CNI, EBS CSI, ALB controller, ExternalDNS,
  CloudWatch agent, and Cluster Autoscaler—no static AWS keys in GitHub.
- CloudWatch Container Insights logs and metrics, an operations dashboard, and
  node CPU, memory, and failure alarms.
- GitHub Actions for Terraform/Helm/Kubernetes validation, informational Trivy
  configuration and secret scanning, infrastructure plan/apply, and independent
  application deployment.

Public request path:

```text
Client -> Route 53 -> HTTPS ALB (ACM) -> Ingress -> front-end ClusterIP
       -> front-end pods -> internal Sock Shop services
```

Terraform owns the platform and its cluster-wide controllers. Helm owns the
application. The controller-created ALB and application DNS alias follow the
application Ingress lifecycle.

## Repository map

| Path | Purpose |
| --- | --- |
| [`infra/bootstrap`](infra/bootstrap) | One-time S3 state backend and GitHub OIDC deployment identity |
| [`infra/environments/dev`](infra/environments/dev) | Dev environment composition and canonical assessment inputs |
| [`infra/modules`](infra/modules) | Reusable network, EKS, IAM, DNS, and observability modules |
| [`deploy/kubernetes/helm-chart`](deploy/kubernetes/helm-chart) | Independently deployable Sock Shop application chart |
| [`deploy/kubernetes/platform`](deploy/kubernetes/platform) | Values for Terraform-managed cluster platform releases |
| [`.github/workflows`](.github/workflows) | Validation, infrastructure, and application workflows |
| [`assessment-docs`](assessment-docs) | Architecture, decisions, evidence, recap, and presentation |

## Recreate and deploy

Prerequisites are Terraform 1.10–1.x, AWS CLI, Helm, and `kubectl`, with access
to the target AWS account and Route 53 hosted zone. The checked-in
`assessment.tfvars.json` contains the non-secret assessment configuration;
workstation-specific CIDRs belong in the ignored `terraform.tfvars` file.

The complete bootstrap, plan/apply, application deployment, verification, and
safe teardown commands are in the [deployment runbook](.github/DEPLOYMENT.md).
The normal sequence is:

1. Provision the one-time bootstrap resources.
2. Run the `Validate` workflow.
3. Run `Deploy infrastructure dev` first with `plan`, review it, then with
   `apply`.
4. Run `Deploy application dev` to install or upgrade Sock Shop through Helm.
5. Verify `https://socks.obadaqaf.com`, Kubernetes health, and CloudWatch.

The application is intentionally not stored in Terraform state. An HPA, image,
replica, PDB, or topology change therefore goes through the application Helm
workflow and does not produce infrastructure churn.

## Local validation

```powershell
terraform fmt -check -recursive infra
terraform -chdir="infra/bootstrap" init -backend=false -input=false
terraform -chdir="infra/bootstrap" validate
terraform -chdir="infra/environments/dev" init -backend=false -input=false
terraform -chdir="infra/environments/dev" validate

helm lint deploy/kubernetes/helm-chart
helm lint deploy/kubernetes/helm-chart `
  --values deploy/kubernetes/helm-chart/values-aws.yaml
```

The GitHub `Validate` workflow additionally renders both Helm profiles, runs
Kubeconform, checks the legacy complete manifest remains synchronized, runs
Actionlint, and reports Trivy `HIGH`/`CRITICAL` configuration or secret
findings. Trivy is currently informational (`exit-code: 0`), so the submission
does not claim that security findings block deployment.

## Documentation and submission material

- [Architecture decisions](assessment-docs/architecture.md)
- [Requirements traceability](assessment-docs/requirements-matrix.md)
- [Trade-offs and production recommendations](assessment-docs/trade-offs.md)
- [Project journey and challenge recap](assessment-docs/project-recap.md)
- [Evidence catalogue](assessment-docs/evidence/README.md)
- [Eight-slide editable presentation](assessment-docs/Sock-Shop-AWS-EKS-Assessment.pptx)

## Important assessment trade-offs

- A single NAT gateway reduces demo cost but is an egress availability risk;
  production should normally use one per AZ or VPC endpoints.
- The legacy databases and RabbitMQ remain single-replica, ephemeral demo
  components. EBS CSI capability exists, but production persistence, backup,
  replication, and restore testing are not claimed.
- The Cluster Autoscaler deployment and its decision logs were captured, but a
  node scale-out event was not included in the final screenshots.
- Manual, reviewed workflow dispatch is used instead of continuous GitOps.
  Argo CD or Flux is recommended for production reconciliation and promotion.

## Upstream application

Sock Shop is the deprecated Weaveworks microservices demo. Its service topology,
images, and known-good `deploy/kubernetes/complete-demo.yaml` baseline were
preserved where practical; this assessment focuses on the AWS platform,
availability controls, observability, and delivery automation. See the
[original application design](internal-docs/design.md) for application details.
