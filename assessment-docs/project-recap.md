# Sock Shop AWS EKS assessment — engineering case study

## Executive summary

This assessment modernized the deprecated Weaveworks Sock Shop repository into
a reproducible AWS deployment without rewriting the application. The completed
solution uses Terraform for AWS infrastructure and cluster-wide platform
services, Helm for the independently released application, and GitHub Actions
for validation and controlled deployment through GitHub OIDC.

The environment was deployed and validated in `eu-west-1`. Evidence was
captured for the EKS nodes, application, ALB, availability controls, HPA,
CloudWatch, workflows, and security scan. The short-lived AWS environment was
then destroyed to stop ongoing costs; the repository, bootstrap resources, and
evidence remain available for review and recreation.

The final implementation provides:

- a multi-AZ VPC with public load-balancer subnets and private EKS workers;
- an EKS managed node group with cost-aware sizing and bounded node scaling;
- HTTPS access through Route 53, ACM, ALB Ingress, and ExternalDNS;
- application availability controls through replicas, PDBs, and topology
  spreading;
- application scaling through Metrics Server and CPU-based HPA;
- node scaling through Cluster Autoscaler;
- CloudWatch logs, Container Insights metrics, alarms, and an operations
  dashboard; and
- separate validation, infrastructure, and application GitHub Actions
  workflows using short-lived AWS credentials.

## 1. Starting point and scope

The supplied project was a fork of the archived
`microservices-demo/microservices-demo` repository. It contained the Sock Shop
microservices, historical deployment examples, a legacy Helm chart, and the
`deploy/kubernetes/complete-demo.yaml` manifest that had already been tested
locally.

The repository did not include a modern assessment-specific AWS EKS platform,
remote Terraform state design, AWS-native ingress, CloudWatch baseline, or
GitHub Actions deployment model. Rebuilding the microservices was outside the
scope of the assessment, so the application topology, service names, upstream
images, and known-good complete manifest were preserved where practical.

Assessment work was isolated on the `assessment/aws-eks` branch in the
`obadaqaf/microservices-demo` fork. This retained the upstream `master` history
while giving reviewers a focused branch and clean ownership boundary for the
new platform work.

The application baseline received only compatibility and determinism fixes
before AWS-specific behavior was added:

- deprecated operating-system selectors were replaced with
  `kubernetes.io/os`; and
- unversioned MongoDB references were pinned to `mongo:4.4.0`.

This approach reduced migration risk: the locally verified application was
preserved first, then infrastructure, availability, scaling, and observability
were introduced around it.

## 2. Implemented architecture

The public request path is:

```text
Client
  -> socks.obadaqaf.com in Route 53
  -> internet-facing Application Load Balancer
  -> HTTPS listener using an ACM certificate
  -> Kubernetes Ingress target group in IP mode
  -> front-end ClusterIP Service
  -> front-end pods
  -> internal Sock Shop services
```

Terraform creates a VPC across two availability zones, with public subnets for
the ALB and private subnets for EKS workers. One shared NAT gateway reduces the
cost of the temporary environment. The EKS API supports private access and a
public endpoint restricted to approved CIDRs.

The managed node group uses `t3a.medium` instances with `t3.medium` as a
fallback. It starts with three workers and is bounded between two and four.
Three medium nodes provided sufficient pod capacity for the highly available
stateless application, EKS add-ons, DaemonSets, and rollout headroom at lower
assessment cost than the initially considered larger instances.

The eight stateless services use two baseline replicas, PDBs with
`minAvailable: 1`, and soft topology spreading across zones and hosts. CPU HPAs
can scale each service from two to four replicas. Cluster Autoscaler can change
the managed node group's desired capacity within Terraform's two-to-four-node
boundary when HPA-created pods cannot be scheduled.

The legacy databases and RabbitMQ remain single-replica, ephemeral demo
components. The EBS CSI driver is installed as platform capability, but the
submission does not claim production data durability, replication, backup, or
restore testing.

CloudWatch Observability supplies Container Insights metrics and centralized
logs. Terraform also creates an operations dashboard and alarms for node
failure, sustained worker CPU, and sustained worker memory. Application Signals
auto-instrumentation is disabled to avoid mutating the legacy services and
creating unnecessary demo telemetry cost.

Detailed architecture decisions are recorded in
[architecture.md](architecture.md), with explicit assessment-versus-production
choices in [trade-offs.md](trade-offs.md).

## 3. Lifecycle and ownership model

Ownership follows operational lifecycle rather than tool convenience.

| Layer | Owner | Rationale |
| --- | --- | --- |
| State bucket, GitHub OIDC provider, deployment role | Terraform bootstrap stack | These resources must exist before environment automation and should survive environment teardown. |
| VPC, IAM, EKS, managed nodes, add-ons, ACM, observability | Terraform environment stack | Stable platform resources benefit from plans, state, and dependency ordering. |
| ALB Controller, ExternalDNS, Metrics Server, Cluster Autoscaler | Terraform-managed Helm releases | These are cluster-wide platform services with AWS and IAM dependencies. |
| Sock Shop workloads, Services, HPA, PDB, topology rules, Ingress | Independent application Helm release | Application releases require a faster lifecycle and must not produce infrastructure changes. |
| Physical ALB, target groups, application DNS alias | AWS controllers reacting to Kubernetes resources | These resources are implementation details of the application Ingress and follow its lifecycle. |

This boundary means an application change such as an image, replica, or HPA
limit is deployed through Helm without changing Terraform state. Infrastructure
changes remain reviewable through a saved Terraform plan.

It also creates an intentional teardown requirement: the application Ingress
must be removed while the AWS Load Balancer Controller and EKS cluster still
exist. After the controller deletes the ALB and application DNS alias,
Terraform can safely destroy the platform. The deployment runbook documents
this order explicitly.

## 4. Repository evolution

The final high-level structure is:

```text
.
├── .github/
│   ├── DEPLOYMENT.md
│   └── workflows/
│       ├── validate.yml
│       ├── infra-dev.yml
│       └── deploy-app-dev.yml
├── assessment-docs/
│   ├── architecture.md
│   ├── requirements-matrix.md
│   ├── trade-offs.md
│   ├── project-recap.md
│   ├── evidence/
│   └── Sock-Shop-AWS-EKS-Assessment.pptx
├── deploy/kubernetes/
│   ├── complete-demo.yaml
│   ├── helm-chart/
│   └── platform/
└── infra/
    ├── bootstrap/
    ├── environments/dev/
    └── modules/
```

The original Sock Shop workloads and Helm templates were retained as the
application foundation. The Helm chart was refactored to support a separate AWS
values overlay, modern Ingress, availability controls, HPA, and safe Cluster
Autoscaler behavior for the legacy data components.

New Terraform roots separate bootstrap resources from the disposable dev
environment. Reusable modules encapsulate networking, IAM, EKS, DNS, and
observability. Platform Helm values live beside the Kubernetes deployment
content, while Terraform owns the actual cluster-wide releases.

Two legacy Terraform state files inherited under `staging/` were removed from
the submission branch. Runtime state, saved plans, and workstation-specific
Terraform variables are ignored and are not part of the delivered repository.

## 5. Implementation approach

The work progressed through three outcome-driven phases.

### Platform and application path

The first phase established remote state, networking, EKS, managed workers,
Pod Identity, core add-ons, and a working Helm application deployment. ACM,
Route 53, the AWS Load Balancer Controller, ExternalDNS, and the Ingress then
provided verified HTTPS access through the public ALB.

### Resilience, scaling, observability, and automation

The second phase added stateless replicas, PDBs, topology spreading, Metrics
Server, HPA, Cluster Autoscaler, CloudWatch logs and metrics, dashboard and
alarms, and the three GitHub Actions workflows. Infrastructure and application
deployment were intentionally separated while sharing one environment
concurrency group.

### Evidence and reviewer handoff

The final phase reconciled implementation claims with captured evidence,
created the requirements matrix and production recommendations, prepared an
editable eight-slide deck with speaker notes, documented safe recreation and
teardown, and removed temporary or sensitive artifacts from the submission.

## 6. Significant challenges and resolutions

### EKS workers joined but remained `NotReady`

The initial workers could not initialize Kubernetes networking because the AWS
VPC CNI was not healthy. The `aws-node` DaemonSet entered
`CrashLoopBackOff`, leaving kubelet with `NetworkPluginNotReady`.

The EKS dependency graph was corrected so the control plane and EKS Pod
Identity Agent exist before VPC CNI, and VPC CNI becomes healthy before the
managed node group and remaining add-ons. Dedicated Pod Identity roles and
explicit add-on dependencies made this bootstrap sequence reproducible.

### Teardown initially failed on EKS and VPC dependencies

An early destroy attempt tried to remove the cluster while managed node groups
were still attached. A later teardown encountered subnets, an internet gateway,
and an ACM certificate still referenced by the controller-created ALB.

Terraform dependencies were corrected so managed nodes are destroyed before
the cluster. The application lifecycle was also separated clearly: uninstall
the application first, wait for ALB and DNS cleanup, then destroy Terraform.
This resolved both the EKS ordering problem and the VPC/ACM dependency errors.

### ALB and DNS ownership required a precise boundary

Managing the complete application through Terraform would have coupled routine
application releases to infrastructure state. Managing ACM and platform IAM
only through the application chart would have obscured stable AWS ownership.

The final design assigns ACM, DNS validation, controllers, and their IAM to
Terraform; the application Helm release owns the Ingress; and the controllers
create the physical ALB and application DNS alias. This preserves one-command
platform provisioning while keeping the application independently deployable.

### CloudWatch resources existed before there was useful reviewer evidence

Creating an observability add-on alone did not demonstrate operational value.
The solution was extended with a curated CloudWatch dashboard, log queries, and
alarms. Evidence now shows the dashboard, log groups and streams, Logs Insights,
and alarm configuration through the AWS console.

### GitHub OIDC initially failed to assume the deployment role

The first workflow used a trust condition that did not match the token subject
issued for the GitHub `dev` environment. The trust relationship was updated to
the immutable repository and environment subject. The workflows now request
`id-token: write` and use short-lived role sessions; no AWS access key is stored
in GitHub.

### GitHub-hosted runners could not reliably refresh EKS resources

The EKS endpoint allowlist initially excluded the ephemeral runner IP. That
could make Terraform's Helm provider unable to read existing releases and
propose false creates.

Each deployment workflow now discovers the runner's public `/32`, temporarily
adds it to the EKS endpoint allowlist, verifies Kubernetes access, performs the
operation, and restores the persistent administrator CIDRs in an `always()`
cleanup step. The checked-in workflow default is an RFC 5737 documentation
address and must be replaced at dispatch time when persistent local access is
required.

### A small HPA edit exposed unrelated Terraform tag normalization

A Terraform plan after an application-only HPA change displayed many in-place
updates. Inspection showed that the updates normalized an inherited `Owner` tag
rather than representing HPA work. Canonical non-sensitive inputs were moved to
`assessment.tfvars.json`, while local overrides remained ignored. HPA changes
are now correctly handled only by the application Helm workflow.

### Validation and security claims needed to remain precise

Workflow syntax validation was made deterministic by pinning Actionlint and its
checksum. Trivy configuration and secret scanning is included for `HIGH` and
`CRITICAL` findings, but `exit-code: '0'` makes the scan informational. The
submission states this explicitly and relies on autoscaling—not the scan—as the
implemented advanced feature.

## 7. Delivery and validation

The `Validate` workflow runs without AWS credentials and checks:

- recursive Terraform formatting and configuration validation;
- Helm lint and rendering for default and AWS profiles;
- Kubernetes schema validation through Kubeconform;
- synchronization of the complete application manifest;
- Trivy configuration and secret scanning; and
- GitHub Actions syntax through Actionlint.

The infrastructure workflow uses manual `plan` or `apply` inputs. It creates a
saved plan from canonical assessment variables, optionally applies that exact
plan, and verifies EKS nodes, platform controllers, the CloudWatch add-on, and
the operations dashboard. It never deploys Sock Shop.

The application workflow independently executes `helm upgrade --install`,
waits for rollouts, verifies Deployments, pods, HPAs, PDBs, and Ingress, runs the
Helm connection test, and validates the public HTTPS endpoint. It never runs
Terraform.

The captured [evidence catalogue](evidence/README.md) demonstrates:

- three healthy managed workers across two availability zones;
- running application Deployments and the public Sock Shop storefront;
- the ALB, HPA, PDBs, and topology-related availability outcome;
- CloudWatch dashboard, logs, queries, and alarms; and
- validation, infrastructure workflow, and Trivy execution.

The deployed HPA screenshot shows the earlier maximum of three replicas. The
final reviewed Helm configuration raises the ceiling to four and passes local
lint/render validation. Cluster Autoscaler decision logs confirm that the
controller was deployed and evaluating the cluster, but the final evidence does
not claim a captured three-to-four-node scale-out event.

Requirement-level status is recorded in
[requirements-matrix.md](requirements-matrix.md).

## 8. Trade-offs and production recommendations

The assessment intentionally favored a demonstrable, short-lived environment
over production completeness.

- **Cost versus egress availability:** one shared NAT gateway reduces cost but
  creates a cross-AZ dependency. Production should normally use one per AZ or
  VPC endpoints where appropriate.
- **Managed Kubernetes versus platform cost:** EKS preserved the existing
  Kubernetes model and reduced control-plane operations, but its fixed cost is
  material for a demo.
- **Small workers versus pod density:** three medium workers were cheaper than
  larger instances while meeting steady-state pod capacity. Production sizing
  should be based on load tests and measured requests and limits.
- **Application HA versus data durability:** only stateless services receive
  multiple replicas and HPA. Production data services require managed multi-AZ
  alternatives or properly replicated StatefulSets, persistent volumes,
  backups, and restore testing.
- **Cluster Autoscaler versus Karpenter:** Cluster Autoscaler fits the existing
  managed node group and assessment scope. Karpenter should be evaluated for
  faster, more flexible production provisioning.
- **Manual deployment versus GitOps:** manual reviewed workflows are easy to
  demonstrate and preserve separation of duties. Argo CD or Flux would add
  continuous reconciliation, promotion, and stronger drift correction.
- **Managed CloudWatch versus a portable observability stack:** CloudWatch
  reduced operational overhead for the assessment. Production should add SLOs,
  request/error/latency metrics, tracing, synthetic checks, and an incident
  destination.
- **Informational scanning versus enforcement:** Trivy visibility is useful,
  but production should block reviewed policy violations, scan and sign images,
  generate SBOMs, and enforce admission policies.

Additional production priorities include IAM Identity Center instead of root
access, separate plan/apply/application roles, private runners or a controlled
network path to EKS, per-environment AWS accounts, immutable image digests,
AWS WAF and ALB access logs, Secrets Manager integration, and scheduled
Terraform drift detection.

## 9. Final outcome and lessons

The assessment produced a complete, reproducible platform rather than a single
successful deployment. The repository clearly separates bootstrap,
infrastructure, platform services, application delivery, validation, evidence,
and presentation material.

The most important engineering lessons were:

- preserve a known-good application baseline before changing its platform;
- model teardown dependencies at the same time as creation dependencies;
- treat CNI and identity add-ons as part of EKS bootstrap, not post-install
  details;
- assign ownership according to lifecycle: Terraform for the platform, Helm
  for the application, and controllers for application-derived AWS resources;
- evaluate cost through pod density and failure behavior, not only EC2 size;
- inspect Terraform actions and causes rather than judging a plan by its count;
- pair observability resources with usable dashboards, queries, and evidence;
- distinguish HPA pod scaling from Cluster Autoscaler node scaling; and
- document limitations precisely instead of presenting a demo baseline as
  production-ready.

The final repository, evidence, and presentation can be reviewed without a
running AWS environment. The [deployment runbook](../.github/DEPLOYMENT.md)
provides the exact sequence required to recreate, verify, update, and safely
destroy the solution.
