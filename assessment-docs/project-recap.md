# Sock Shop AWS EKS assessment - project recap and decision record

## Document purpose

This document records how the Avertra DevOps assessment evolved from an old,
locally tested Sock Shop repository into a repeatable AWS EKS deployment. It is
both a technical recap and a source document for the Day 3 architecture write-up,
evidence collection, presentation, and demo rehearsal.

It intentionally distinguishes between:

- what the assessment explicitly required;
- what has been implemented and tested during Days 1 and 2;
- compromises made for a short-lived, cost-conscious demonstration; and
- changes recommended before treating the solution as production-ready.

The implementation branch is `assessment/aws-eks` in the fork
`obadaqaf/microservices-demo`.

---

## 1. Starting point

### 1.1 Assessment objective

The supplied assessment asked for an Infrastructure as Code and automated
deployment solution for a scalable and resilient web application. The required
capabilities were:

- provision infrastructure using Terraform, Ansible, or CloudFormation;
- provide compute, load balancing, database/storage-related infrastructure;
- support high availability, scalability, and fault tolerance;
- deploy the application automatically and repeatably;
- provide monitoring and logging;
- implement at least one advanced feature:
  - drift detection/remediation;
  - automated security/compliance scanning;
  - blue-green or canary delivery; or
  - autoscaling based on application metrics;
- document architecture decisions, setup, requirement coverage, trade-offs, and
  production recommendations; and
- present the solution, challenges, and lessons learned.

The required repository output was a fork of the supplied GitHub repository
containing the implementation, documentation, and presentation material.

### 1.2 Upstream repository state

The application is the Weaveworks Sock Shop microservices demo. The personal
repository is a confirmed GitHub fork of
`microservices-demo/microservices-demo`.

Important facts about the starting repository:

- the upstream repository was archived and its `master` branch ended at the
  `Add deprecation notice` commit;
- it contained many historical deployment methods: Kubernetes YAML, a Helm
  chart, Docker Compose, ECS, Nomad, and older Terraform examples;
- its Kubernetes resources and chart were built for older Kubernetes versions;
- it already defined the application topology and container images, so rewriting
  the microservices was outside the assessment scope;
- the selected `complete-demo.yaml` had already been tested locally before AWS
  work began; and
- no modern AWS EKS platform, remote Terraform state design, AWS-native ingress,
  CloudWatch baseline, or assessment-specific CI/CD workflow existed.

The `master` branch was preserved as the upstream baseline. Assessment work was
isolated on a dedicated `assessment/aws-eks` branch. This provided a clean diff,
kept the original project recoverable, and made the assessment narrative visible
through small, purpose-specific commits.

### 1.3 What was deliberately preserved

We did not redesign Sock Shop itself. We retained:

- the original microservice boundaries and service-to-service names;
- the upstream container images and application behavior;
- the logical contents of `deploy/kubernetes/complete-demo.yaml` as the first
  known-good deployment baseline;
- the existing Helm chart templates as a starting point rather than creating a
  second unrelated chart; and
- unrelated upstream deployment examples for historical context.

The first application changes were deliberately small compatibility fixes:

- deprecated `beta.kubernetes.io/os` selectors became
  `kubernetes.io/os`; and
- unversioned MongoDB images were pinned to `mongo:4.4.0` to preserve the
  locally tested behavior and reduce image drift.

The individual manifests were synchronized with the tested complete manifest.
Only after preserving that baseline did we introduce AWS, availability, and
autoscaling behavior through the existing Helm chart.

---

## 2. Architecture we selected

### 2.1 High-level view

```mermaid
flowchart TB
    Developer[Developer / GitHub commit]
    Validate[GitHub Actions - Validate]
    InfraFlow[GitHub Actions - Infrastructure]
    AppFlow[GitHub Actions - Application]
    OIDC[GitHub OIDC]
    State[(Encrypted versioned S3 state)]

    Developer --> Validate
    Developer --> InfraFlow
    Developer --> AppFlow
    InfraFlow --> OIDC
    AppFlow --> OIDC
    InfraFlow --> State

    subgraph AWS[AWS eu-west-1]
        R53[Route 53 hosted zone]
        ACM[ACM certificate]
        CW[CloudWatch logs, metrics, alarms, dashboard]

        subgraph VPC[Multi-AZ VPC - 10.20.0.0/16]
            PublicA[Public subnet - AZ A]
            PublicB[Public subnet - AZ B]
            NAT[NAT gateway - one for demo]

            subgraph EKS[Amazon EKS]
                Nodes[Managed nodes in private subnets]
                Platform[Platform controllers]
                Apps[Sock Shop Helm release]
                Platform --> Apps
            end

            ALB[Internet-facing ALB]
            PublicA --> ALB
            PublicB --> ALB
            PublicA --> NAT
            NAT --> Nodes
        end

        Internet[Internet user] --> R53
        R53 --> ALB
        ACM --> ALB
        ALB --> Apps
        EKS --> CW
    end

    InfraFlow --> VPC
    AppFlow --> Apps
```

### 2.2 Request path

The public request path is:

```text
User
  -> socks.obadaqaf.com in Route 53
  -> internet-facing Application Load Balancer
  -> HTTPS listener using an ACM certificate
  -> Kubernetes Ingress target group in IP mode
  -> front-end ClusterIP Service
  -> front-end pods
  -> internal Sock Shop microservices
```

HTTP is redirected to HTTPS. The ALB targets pod IPs directly, avoiding an extra
NodePort hop.

### 2.3 Ownership boundaries

| Layer | Owner | Why |
| --- | --- | --- |
| State bucket, OIDC provider, GitHub deployment role | Terraform bootstrap stack | These resources must exist before the environment pipeline and should survive environment destruction. |
| VPC, subnets, routes, NAT, EKS, nodes, IAM, EKS add-ons | Terraform environment stack | Stable AWS infrastructure benefits from plans, dependency ordering, and remote state. |
| ACM certificate and DNS validation records | Terraform environment stack | Certificate creation and renewal are infrastructure concerns independent of an app rollout. |
| AWS Load Balancer Controller, ExternalDNS, Metrics Server, Cluster Autoscaler | Terraform-managed Helm releases | They are cluster-wide platform services with AWS/IAM dependencies. |
| CloudWatch add-on, log groups, alarms, dashboard | Terraform environment stack | They are platform observability resources and must be reproducible with the cluster. |
| Sock Shop Deployments, Services, HPA, PDB, topology constraints, Ingress | Independent application Helm release | Application releases need a faster lifecycle and must be upgradeable without changing Terraform state. |
| Physical ALB, target groups, and application Route 53 alias | AWS controllers reacting to the application Ingress | These resources are implementation details of the Kubernetes application API. They are removed when the Ingress/application is removed. |

This boundary is central to the design: Terraform creates the platform capable
of serving applications; Helm owns the application declaration; AWS controllers
translate the declaration into ALB and DNS resources.

---

## 3. Core design decisions and deep trade-offs

### 3.1 Terraform instead of Ansible or CloudFormation

Terraform was selected because the assessment emphasized repeatable
infrastructure provisioning, execution plans, drift visibility, and modularity.
It also manages AWS resources and Helm releases through a consistent dependency
graph.

Trade-offs:

- CloudFormation would provide tighter AWS-native integration but would make the
  solution AWS-specific and less familiar across providers.
- Ansible is excellent for configuration management and orchestration but is not
  as strong as Terraform for declarative resource lifecycle and plan review.
- Terraform introduces state management and provider coordination. We therefore
  created an explicit S3 backend bootstrap and pinned provider versions.

### 3.2 EKS instead of raw EC2, self-managed Kubernetes, or ECS

Sock Shop already ships as Kubernetes workloads. EKS preserved that model while
moving control-plane operations, availability, and upgrades to a managed AWS
service.

Trade-offs:

- raw EC2 or self-managed Kubernetes would increase operating-system,
  control-plane, patching, and lifecycle work without adding assessment value;
- ECS would be simpler and possibly cheaper for AWS-only operation, but would
  require translating the existing Kubernetes deployment model;
- EKS has a fixed control-plane cost and several controllers/add-ons, which is
  material for a temporary demo.

For a Kubernetes-focused assessment, the operational clarity and reuse of the
existing application model outweighed EKS cost.

### 3.3 Modular Terraform and a separate bootstrap state

The Terraform layout uses reusable modules for network, IAM, EKS, DNS, and
observability. A small bootstrap root creates the S3 backend and GitHub OIDC
deployment identity; the dev environment then consumes that backend.

Benefits:

- clear ownership and review boundaries;
- reusable modules without copying resources;
- the environment can be destroyed without deleting its own state bucket or CI
  identity; and
- state is versioned, encrypted, public access is blocked, TLS is required, and
  native S3 state locking is enabled.

Trade-off: bootstrapping cannot use a backend that does not yet exist, so the
bootstrap stack has its own lifecycle and must be destroyed last.

### 3.4 Multi-AZ networking with private workers

The VPC spans two availability zones with public and private subnets. The ALB
uses public subnets; EKS worker nodes use private subnets. The Kubernetes API has
private access plus a public endpoint restricted to approved `/32` CIDRs.

This improves isolation and allows a node failure or availability-zone issue to
be tolerated by workloads scheduled elsewhere.

The demo uses one shared NAT gateway to reduce cost. This creates a cross-zone
dependency and a single egress failure point. Production should normally use one
NAT gateway per availability zone or replace much NAT traffic with VPC endpoints.

### 3.5 Cost-conscious worker sizing

Large general-purpose instances such as `m6i.large` were considered excessive
for this assessment. The selected node group uses:

- `t3a.medium` first, with `t3.medium` as a compatible fallback;
- On-Demand capacity for predictable demonstrations;
- 20 GiB node disks; and
- minimum 2, desired 3, maximum 4 nodes.

Two medium nodes do not provide enough pod slots for the steady-state HA
application plus EKS and platform DaemonSets/controllers. Three medium nodes are
cheaper than two large nodes, spread across two zones, and leave rollout
headroom.

Cluster Autoscaler completes the HPA-to-node elasticity chain. It discovers the
managed node group's Auto Scaling group and changes only desired capacity within
Terraform's minimum two and maximum four nodes. Three remains the initial desired
capacity; under load, unschedulable HPA-created pods can trigger a fourth node.

### 3.6 ALB Ingress plus ClusterIP instead of a LoadBalancer Service

The front end remains a `ClusterIP` Service behind an ALB Ingress.

Advantages:

- Layer 7 host/path routing;
- centralized TLS termination and HTTP-to-HTTPS redirect;
- direct pod-IP targets;
- one ALB can later serve multiple routes; and
- clearer separation between the internal Service and public exposure.

A `LoadBalancer` Service would usually create an L4 Network Load Balancer for
this configuration and would not provide the same HTTP routing features.

### 3.7 Platform controllers in Terraform, application in Helm

We initially kept platform values in `deploy/kubernetes/platform` and considered
installing the controllers separately. That would have made environment creation
and destruction multi-step and easy to forget.

The final design keeps their values files in the platform directory but manages
the releases through Terraform:

- AWS Load Balancer Controller;
- ExternalDNS;
- Metrics Server; and
- Cluster Autoscaler.

The Sock Shop release stays outside Terraform. This prevents a normal
application change, such as changing HPA maximum replicas, from producing an
infrastructure plan.

Trade-off: the Terraform Helm provider must be able to reach and authenticate to
EKS during refresh, plan, apply, and destroy. This became an important pipeline
challenge and led to explicit connectivity preflight checks.

### 3.8 Pod Identity instead of static AWS credentials

Dedicated IAM roles are used for the VPC CNI, EBS CSI, AWS Load Balancer
Controller, ExternalDNS, Cluster Autoscaler, and CloudWatch agent. EKS Pod
Identity connects each role to its Kubernetes service account. Cluster
Autoscaler's mutating permissions are condition-scoped to Auto Scaling groups
tagged as owned by `sock-shop-dev`.

This avoids static AWS keys in pods and prevents unrelated workloads from
sharing broad node-role permissions. ExternalDNS is restricted to the selected
Route 53 hosted zone. Production IAM policies should be reviewed further for
resource-level scoping where AWS APIs allow it.

### 3.9 Stateless HA without pretending the data tier is HA

Eight stateless services receive the HA profile:

- front-end;
- carts;
- catalogue;
- orders;
- payment;
- queue-master;
- shipping; and
- user.

For each service, the AWS profile enables:

- HPA from 2 to 4 replicas;
- CPU target of 70%;
- a 300-second scale-down stabilization window;
- PDB with `minAvailable: 1`; and
- soft topology spreading across zone and hostname.

`ScheduleAnyway` was selected for topology spreading so a small demo cluster can
recover even when perfectly balanced placement is temporarily impossible. The
cost is that placement is a preference, not an absolute guarantee.

PDBs protect voluntary disruptions such as node drains; they cannot guarantee
availability during simultaneous involuntary node or zone failures.

The MongoDB, Redis, RabbitMQ, and other legacy stateful components remain
single-instance demo workloads. EBS CSI is installed, but production-grade
persistent volumes, backups, replication, and managed-data migration are not
complete. A production design should move these responsibilities to services
such as DocumentDB/MongoDB Atlas, ElastiCache, Amazon MQ, or other validated
managed equivalents.

### 3.10 CPU-based HPA and Metrics Server

Metrics Server supplies Kubernetes resource metrics to `autoscaling/v2` HPAs.
CPU was selected as the default signal because the existing services have
resource requests and CPU responds predictably during an HTTP load demo.

Memory-based scaling remains optional. Several legacy services use a high share
of their requested memory while idle; enabling an 80% memory target would cause
unhelpful permanent scale-out.

HPA maximum replicas was temporarily reduced from 4 to 3 while reviewing the
small-cluster capacity and demonstration goal, then restored to 4 for the final
submission so the HPA can demonstrate a wider application scale-out range.
Cluster Autoscaler still bounds worker capacity at four nodes, and three desired
nodes remain necessary at steady state because system and platform pods consume
additional pod slots.

### 3.11 Cluster Autoscaler instead of Karpenter for the assessment

Cluster Autoscaler was selected because the design already uses one EKS managed
node group. It supports managed-node-group auto-discovery and respects the
existing minimum, desired, and maximum boundaries without replacing the compute
model.

The Helm chart is pinned, while the controller image minor is derived from the
actual EKS Kubernetes version because cross-minor Cluster Autoscaler compatibility
is unsupported. One replica is intentional: leader election makes the controller
highly available when replicas are added, but scaling decisions are performed by
only one active replica.

The assessment uses a least-waste expander, a 30-second scan interval, and
five-minute scale-down delay/unneeded timings. This is responsive enough for the
demo while avoiding the API pressure of a 10-second scan. Production timings
must be tuned against real provisioning latency and disruption tolerance.

Karpenter remains the production evolution for spiky or diverse compute because
it can select from broader instance types and provision directly from workload
requirements. Introducing NodePools and EC2NodeClasses here would replace rather
than incrementally extend the managed-node-group design.

### 3.12 CloudWatch instead of operating Prometheus, Grafana, and ELK

The AWS-managed CloudWatch Observability EKS add-on and Container Insights were
chosen to minimize platform administration while satisfying metrics, logs, and
UI visibility requirements.

The implementation includes:

- application, data-plane, host, and performance log groups;
- EKS control-plane logs;
- 14-day log retention;
- enhanced Container Insights;
- a CloudWatch dashboard showing CPU, memory, node count, failed nodes, Sock
  Shop pod count, application errors, audit events, and alarm status; and
- alarms for failed nodes, high node CPU, and high node memory.

Application Signals auto-instrumentation is disabled to avoid mutating legacy
pods and creating unnecessary request-based telemetry cost. Alarm notification
ARNs are optional, avoiding an unconfirmed SNS subscription during automated
assessment deployment.

Trade-off: the solution has strong infrastructure and log visibility but does
not yet provide distributed tracing, service-level objectives, or a rich
application service map.

### 3.13 GitHub Actions with OIDC instead of long-lived credentials

The pipeline uses GitHub OIDC to assume a dedicated AWS role. No AWS access keys
are stored in GitHub.

The role trust is limited to the repository's immutable owner/repository IDs and
the `dev` environment subject. The environment stack separately grants this role
an EKS access entry with the cluster-admin policy needed by the assessment
deployment workflow.

Initial local AWS work used the account's root login at the user's explicit
request. That was accepted only as an assessment shortcut. Production and normal
administrative work should use an IAM Identity Center or delegated role with
MFA, least privilege, and auditable sessions. Root credentials should be secured
and reserved for account-level recovery tasks.

### 3.14 Direct Helm deployment instead of Argo CD or Flux

The application workflow currently authenticates to EKS and runs
`helm upgrade --install` with rollback, wait, tests, rollout checks, ALB checks,
and an HTTPS request.

This was selected because it:

- directly demonstrates the assessment's GitHub Actions deployment requirement;
- is simple to explain and rehearse;
- reuses the existing Helm chart; and
- avoids running another controller stack on small workers.

The trade-off is that GitHub Actions needs Kubernetes API access and deployment
credentials, and reconciliation occurs only when the workflow runs.

For a long-lived production platform, Argo CD or Flux would be preferable:
Git becomes the continuously reconciled source of truth, drift can self-heal,
and CI no longer requires direct deployment access. Argo CD is especially useful
for an interview/demo because its UI clearly displays desired versus live state,
health, history, and synchronization status.

### 3.15 Manual destruction instead of an automatic destroy workflow

Destruction remains an explicit local operation. This is deliberate because a
destroy workflow is the highest-risk automation in the repository, and no
required-reviewer protection was requested for the assessment environment.

The correct order is:

1. uninstall the independent `sock-shop` Helm release;
2. wait for the AWS Load Balancer Controller and ExternalDNS to remove
   application-owned ALB/DNS resources;
3. create a saved Terraform destroy plan;
4. review it; and
5. apply exactly that plan.

The bootstrap stack remains so the S3 backend, OIDC provider, and deployment
role can recreate the environment later.

A production pipeline could add a manual destroy workflow, but it should require
an exact typed confirmation, an approval-protected environment, a saved destroy
plan, concurrency locking, application cleanup, and post-destroy verification.

---

## 4. Repository evolution and high-level structure

### 4.1 Fork and branch strategy

- Upstream: `microservices-demo/microservices-demo`
- Fork: `obadaqaf/microservices-demo`
- Preserved baseline branch: `master`
- Assessment branch: `assessment/aws-eks`

GitHub currently uses `assessment/aws-eks` as the fork's default branch. The
assessment branch contains 18 focused commits after the upstream baseline. At
the time of this recap, the audited diff from `master` contains 101 changed
paths, approximately 4,060 insertions, and 224 deletions. Most additions are
new Terraform, CI/CD, Helm capabilities, and documentation rather than changes
to application code.

### 4.2 High-level file structure

```text
microservices-demo/
├── .github/
│   ├── DEPLOYMENT.md                 # CI/CD and operations runbook
│   └── workflows/
│       ├── validate.yml              # Terraform, Helm, schema, security, workflow checks
│       ├── infra-dev.yml             # Manual Terraform plan/apply and platform verification
│       └── deploy-app-dev.yml        # Manual independent application Helm deployment
│
├── assessment-docs/
│   ├── README.md                     # Documentation index
│   ├── architecture.md               # Incremental architecture decisions
│   ├── requirements-matrix.md        # Requirement traceability
│   ├── trade-offs.md                 # Demo versus production decisions
│   └── project-recap.md              # This full journey and decision record
│
├── deploy/kubernetes/
│   ├── complete-demo.yaml            # Preserved locally tested baseline
│   ├── manifests/                    # Source manifests synchronized with the baseline
│   ├── helm-chart/
│   │   ├── templates/                # Refactored existing application templates
│   │   │   ├── hpa.yaml              # New stateless HPAs
│   │   │   ├── pdb.yaml              # New disruption budgets
│   │   │   ├── ingress.yaml          # Modern configurable Ingress
│   │   │   └── tests/                # Helm application connection test
│   │   ├── values.yaml               # Default/local profile and HA controls
│   │   ├── values-aws.yaml           # AWS ALB/domain/HA overlay
│   │   └── values.schema.json        # Values validation
│   └── platform/
│       ├── aws-load-balancer-controller-values.yaml
│       ├── external-dns-values.yaml
│       └── metrics-server-values.yaml
│
└── infra/
    ├── README.md                     # Terraform layout and teardown overview
    ├── bootstrap/
    │   ├── main.tf                   # Secure/versioned S3 backend bucket
    │   └── github-actions.tf         # GitHub OIDC provider, role, and policy
    ├── environments/dev/
    │   ├── backend.tf                # S3 backend declaration
    │   ├── assessment.tfvars.json    # Canonical non-secret dev inputs
    │   ├── main.tf                   # Module composition
    │   ├── ci-access.tf              # GitHub role EKS access entry
    │   ├── platform.tf               # Terraform-owned platform Helm releases
    │   ├── providers.tf              # AWS and Helm provider configuration
    │   └── outputs.tf                # Cluster, endpoint, certificate, dashboard outputs
    └── modules/
        ├── network/                  # VPC, subnets, routes, NAT, Kubernetes subnet tags
        ├── iam/                      # Cluster/node/workload/controller IAM roles and policies
        ├── eks/                      # EKS, managed nodes, managed add-ons, Pod Identity
        ├── dns/                      # ACM certificate and Route 53 validation
        └── observability/            # CloudWatch add-on, logs, alarms, dashboard
```

### 4.3 Reused, refactored, added, and removed

| Category | Summary |
| --- | --- |
| Kept | Application architecture, service names, container behavior, most legacy repository content, and the complete manifest as the first tested baseline. |
| Lightly modernized | `complete-demo.yaml` and individual manifests: stable MongoDB tag and current Linux node selector label. |
| Refactored | Existing Helm chart: modern Ingress, configurable service type, resources, schema validation, tests, HA helpers, topology spread, HPA, PDB, and AWS overlay. |
| Added | Entire `infra/` AWS Terraform design, platform controller values, CloudWatch module, GitHub OIDC/bootstrap, workflows, deployment runbook, and assessment documentation. |
| Replaced | Old upstream `.github/workflows/main.yaml` was removed and replaced by assessment-specific validation, infrastructure, and application workflows. |
| Later split | The first combined Terraform-plus-Helm deploy workflow was replaced by independent infrastructure and application workflows after a chart-only change produced a confusing Terraform plan. |

---

## 5. Milestone plan

### Day 1 - establish a working AWS platform and application path

1. Preserve the locally tested manifest baseline.
2. Scaffold bootstrap, environment, and reusable Terraform modules.
3. Build the S3 backend, multi-AZ VPC, EKS, managed nodes, IAM, and add-ons.
4. Right-size the environment for assessment cost.
5. Deploy Sock Shop through the existing Helm chart.
6. Add the AWS Load Balancer Controller, ExternalDNS, ACM, Route 53 integration,
   and HTTPS ALB access.
7. Move cluster-wide platform releases under Terraform ownership so one
   infrastructure apply/destroy controls the platform.

Day 1 exit criterion: `https://socks.obadaqaf.com` works through an AWS ALB and
the platform can be reproduced from Terraform plus the independent Helm release.

### Day 2 - resilience, observability, and automation

1. Add multiple stateless replicas, PDBs, topology spreading, Metrics Server,
   and CPU HPAs.
2. Add Cluster Autoscaler so unschedulable HPA pods can grow the managed node
   group from three to four workers.
3. Tune HPA maximum replicas for the cost-conscious cluster.
4. Add CloudWatch Container Insights, logs, alarms, and a visible dashboard.
5. Build GitHub Actions validation and deployment workflows.
6. Replace static CI credentials with GitHub OIDC.
7. Diagnose OIDC, EKS access, runner networking, Terraform tag drift, and Helm
   refresh behavior.
8. Split infrastructure and application workflows so application changes do not
   produce or apply Terraform plans.

Day 2 exit criterion: HA/autoscaling resources exist, CloudWatch has usable UI
evidence, validation runs in GitHub Actions, and infrastructure/application have
independent manual deployment paths.

### Day 3 - communicate and demonstrate

1. Finalize architecture, setup, trade-offs, requirement coverage, and
   production recommendations.
2. Capture reproducible screenshots and CLI evidence.
3. Produce a concise 6-8 slide presentation.
4. Rehearse clean infrastructure creation, application deployment, HTTPS access,
   CloudWatch visibility, HPA scale-out, and cleanup.

This recap is the starting source for Day 3 rather than the final presentation.

---

## 6. Implementation journey, challenges, and solutions

### 6.1 Preserving a trusted baseline before refactoring

Challenge: moving an old microservices demo to EKS while simultaneously changing
its deployment mechanism would create too many variables.

Solution: preserve and commit the known-good `complete-demo.yaml`, synchronize
its component manifests, then evolve the existing Helm chart gradually. Local
functionality remained the control case while infrastructure changed around it.

Lesson: establish a known-good application baseline before debugging a new cloud
platform.

### 6.2 Cost versus pod capacity

Challenge: large `m5/m6` instances were unnecessarily expensive, but two small
nodes lacked enough pod slots once EKS DaemonSets, controllers, two replicas of
eight services, and database pods were counted.

Solution: use three `t3a.medium`/`t3.medium` workers. Keep multi-AZ placement and
On-Demand reliability while limiting HPA maximum replicas to three.

Lesson: Kubernetes sizing is not only CPU and memory. Maximum pods per ENI,
DaemonSet overhead, rollout surge, and failure headroom matter.

### 6.3 EKS nodes stuck `NotReady`

Observed failure:

- both managed nodes reported `NetworkPluginNotReady`;
- the `aws-node` DaemonSet was in `CrashLoopBackOff`; and
- the VPC CNI health endpoint never became ready.

Root cause: node creation could race ahead of a healthy managed VPC CNI and Pod
Identity bootstrap. Without CNI networking, nodes could not become Ready, and
normal pods could not be scheduled.

Solution:

- disable implicit self-managed bootstrap add-ons;
- explicitly create the EKS Pod Identity Agent;
- create the VPC CNI managed add-on with its dedicated Pod Identity role;
- make the managed node group depend on both; and
- install CoreDNS, kube-proxy, and EBS CSI in the correct later phase.

The same dependency graph improves destruction ordering: Terraform reverses it,
removing dependent add-ons/nodes before deleting the cluster.

Lesson: an EKS control plane being `ACTIVE` does not mean nodes are ready. The
network add-on is part of the bootstrap critical path.

### 6.4 Cluster destruction failed because node groups were attached

Observed failure: EKS returned `ResourceInUseException: Cluster has nodegroups
attached` during destroy.

Contributing problem: the initial resource dependency design did not make the
bootstrap and teardown relationship explicit enough, and a previously
interrupted apply/state-lock situation complicated retries.

Solution: model add-on and node dependencies explicitly in Terraform, retain
state locking, and keep the application cleanup step ahead of infrastructure
destroy. A normal environment destroy can now follow Terraform's reverse
dependency graph.

Lesson: seamless destruction is designed at creation time. Resources created by
Kubernetes controllers must also be removed while those controllers still exist.

### 6.5 Deciding where ALB and DNS belong

Challenge: ALB, certificate, DNS, controller, Ingress, and application Service
cross both AWS infrastructure and Kubernetes application boundaries. Putting
everything in Helm would hide critical AWS dependencies; putting the entire
application in Terraform would couple every release to infrastructure state.

Solution:

- Terraform owns ACM, DNS validation, IAM, EKS Pod Identity, platform Helm
  releases, and controller configuration;
- the application Helm chart owns the Ingress and front-end ClusterIP Service;
- the AWS Load Balancer Controller creates the physical ALB; and
- ExternalDNS creates the application alias in the existing hosted zone.

Lesson: ownership should follow lifecycle. The ALB is infrastructure in AWS, but
its lifecycle is driven by the application's Kubernetes Ingress.

### 6.6 CloudWatch existed, but UI evidence was missing

Challenge: log groups and metrics alone satisfied the data path but did not give
an interviewer a quick visual demonstration.

Solution: add a Terraform-managed CloudWatch dashboard with utilization, health,
pod count, application-error, audit-event, and alarm widgets. Expose the
dashboard name and URL as Terraform outputs and validate it in the pipeline.

Lesson: observability is not only collection. A useful view and clear navigation
matter during both operations and assessment evidence.

### 6.7 GitHub OIDC role could not be assumed

Observed failure: GitHub Actions returned
`Not authorized to perform sts:AssumeRoleWithWebIdentity`.

Root cause: the trust policy subject did not match GitHub's immutable repository
identity subject format for this repository/environment.

Solution: build the exact trust subject from immutable GitHub owner and
repository IDs plus the `dev` environment, while retaining the required
`sts.amazonaws.com` audience condition.

Lesson: OIDC failures are usually an exact claim mismatch. Compare the token's
`sub` and `aud` claims with the IAM trust policy instead of broadening trust.

### 6.8 A one-line HPA change produced `3 to add, 40 to change`

Observed behavior: changing only HPA maximum replicas from four to three led the
infrastructure workflow to show three Helm additions and forty AWS updates.

There were two independent causes:

1. The forty updates were mostly a one-time tag normalization. Existing
   resources had `Owner=replace-me`, while the versioned
   `assessment.tfvars.json` said `Owner=Obada`. Terraform counts the same tag
   update once for every resource.
2. The three proposed additions were false creates for existing platform Helm
   releases. The GitHub runner's temporary IP had been included only in the
   proposed Terraform configuration. Before apply, the Helm provider could not
   reliably reach EKS during refresh, so the releases appeared absent.

Solution:

- make `assessment.tfvars.json` the canonical shared environment input;
- restrict ignored `terraform.tfvars` to workstation-specific CIDR and role
  overrides;
- temporarily add the current runner `/32` before Terraform refresh;
- verify Kubernetes authorization and existing platform releases before plan;
- restore persistent endpoint CIDRs in an `always()` cleanup step; and
- split the combined deployment into independent infrastructure and application
  workflows.

Result: an HPA-only change is deployed by the application workflow and does not
run Terraform. The remaining forty in-place tag updates are safe, expected, and
will disappear after one infrastructure apply normalizes the tags.

Production note: temporarily updating a public endpoint allowlist is suitable
for this assessment but causes out-of-band endpoint changes around a Terraform
run. A self-hosted runner in the VPC, a private EKS endpoint, VPN/Direct Connect,
or a controlled runner network would be cleaner in production.

### 6.9 Workflow validation was environment-sensitive

Challenge: Actionlint installation and optional shell tooling produced
environment-dependent validation behavior.

Solution: pin Actionlint to a deterministic release and checksum, and configure
the validation invocation so missing optional local analyzers do not make YAML
syntax validation inconsistent.

Lesson: pipeline validation tooling is part of the supply chain and should be
versioned and verified like application dependencies.

### 6.10 Security scan exists but is not yet a hard gate

The validation workflow runs Trivy configuration and secret scanning for
`HIGH` and `CRITICAL` findings across Terraform and Helm/Kubernetes content.
However, `exit-code: '0'` currently makes findings informational.

This means:

- security scanning is included;
- the autoscaling feature independently satisfies the assessment's requirement
  to implement at least one advanced feature; but
- it would be inaccurate to claim that security findings currently block
  deployment.

Recommended Day 3 hardening: change Trivy to `exit-code: '1'` after reviewing
and suppressing only justified findings, and add vulnerability scanning for the
actual container images or an ECR-based image promotion process.

---

## 7. Current pipeline behavior

### 7.1 Validate

Triggers on pull requests, pushes to `master` and `assessment/aws-eks`, and
manual dispatch. It has no AWS credentials.

Checks include:

- recursive Terraform formatting;
- Terraform initialization without a backend and configuration validation;
- Helm lint with default and AWS profiles;
- Helm template rendering;
- Kubernetes schema validation through Kubeconform;
- synchronization of the complete manifest;
- Trivy misconfiguration and secret scanning; and
- Actionlint workflow syntax checks.

### 7.2 Deploy infrastructure dev

Manual inputs select `plan` or `apply` and persistent administrator CIDRs.

The workflow:

1. assumes the AWS role through OIDC;
2. calculates the current runner `/32`;
3. temporarily permits runner access to the existing EKS endpoint;
4. initializes the S3 backend;
5. verifies Kubernetes access and existing platform Helm releases;
6. creates a saved Terraform plan using canonical assessment variables;
7. optionally applies exactly that saved plan;
8. verifies nodes, controllers, the CloudWatch add-on, and dashboard; and
9. restores persistent EKS endpoint CIDRs even after a failure.

It does not deploy Sock Shop.

### 7.3 Deploy application dev

The application workflow:

1. assumes the same short-lived OIDC role;
2. temporarily permits runner access to EKS;
3. verifies cluster authorization and required platform releases;
4. executes `helm upgrade --install` with the AWS values overlay, rollback on
   failure, wait, and timeout;
5. checks Deployments, pods, HPAs, PDBs, and Ingress;
6. runs the Helm connection test;
7. waits for an ALB hostname and validates the public HTTPS URL; and
8. restores persistent endpoint CIDRs.

It does not run Terraform. Both deployment workflows share a concurrency group,
so they cannot modify the same environment simultaneously.

---

## 8. Requirement coverage after Days 1 and 2

| Assessment area | Current implementation | Honest status |
| --- | --- | --- |
| Infrastructure as Code | Terraform bootstrap, dev composition, reusable modules, pinned providers, S3 remote state | Implemented and exercised |
| Compute/network | Multi-AZ VPC, private managed EKS nodes, restricted API endpoint | Implemented and exercised |
| Load balancing/TLS/DNS | ALB Ingress, ClusterIP front end, ACM, Route 53, ExternalDNS | Implemented and exercised |
| Automated deployment | Separate Terraform infrastructure and Helm application GitHub Actions workflows | Implemented; manual dispatch by design |
| High availability | Multi-AZ nodes, stateless replicas, PDBs, topology preferences | Implemented for stateless services; legacy data tier excluded |
| Scalability | CPU HPA from 2 to 4 plus Cluster Autoscaler within 2-4 managed nodes | HPA validated; Cluster Autoscaler deployed and decision logs captured, but no node scale-out event is included in the final evidence |
| Fault tolerance | Managed EKS, multi-AZ placement, PDBs, managed add-ons | Partial by design; single NAT and stateful services remain demo limitations |
| Monitoring/logging | CloudWatch add-on, Container Insights, control-plane/application logs, dashboard, alarms | Implemented and UI-tested |
| Storage | EBS CSI managed add-on and IAM | Driver implemented; application persistence/backups not completed |
| Advanced feature | Application-metric autoscaling; informational security scan | Autoscaling requirement satisfied |
| Security automation | Trivy config/secret scan | Implemented but not blocking |
| Drift visibility | Terraform plan compares desired, state, and live infrastructure | Available on demand; no scheduled auto-remediation |
| Blue-green/canary | Not selected | Not implemented |
| Documentation/presentation | Architecture, runbook, trade-offs, recap, evidence catalogue, and eight-slide deck | Complete in the submission branch |

---

## 9. What is intentionally retained after destroying the environment

The short-lived AWS environment can be destroyed without losing the project.

Environment destruction removes:

- the application namespace and controller-created ALB/DNS alias, after explicit
  Helm cleanup;
- EKS platform releases and add-ons;
- managed node group and EKS cluster;
- VPC, subnets, routes, NAT gateway, and related networking;
- environment IAM roles and policies;
- ACM certificate and its validation record; and
- CloudWatch environment dashboard, alarms, and retained log groups.

It preserves:

- the local and GitHub repository, branches, commits, workflows, and docs;
- the existing Route 53 hosted zone, which is supplied as an input rather than
  created by this stack;
- the bootstrap S3 state bucket and its history;
- the GitHub OIDC provider and deployment role; and
- the ability to recreate the environment from the same code.

This separation makes destroy/recreate a meaningful repeatability demonstration.

---

## 10. Production recommendations

### Identity and access

- Stop using root for normal work; use IAM Identity Center or a delegated role
  with MFA.
- Split the broad assessment deployment role into plan, apply, and application
  deployment roles where practical.
- Tighten AWS resource scoping and reduce cluster-admin privileges for the app
  workflow.
- Use a private EKS endpoint and a self-hosted/private runner or controlled
  network path instead of updating public CIDRs per run.

### Network and availability

- Use one NAT gateway per availability zone or add VPC endpoints and evaluate
  centralized egress.
- Consider three availability zones for production.
- Add AWS WAF, ALB access logs, Shield considerations, and stricter network
  policies.
- Add Route 53 health/failover design if regional resilience is required.

### Compute and autoscaling

- Evaluate Karpenter as the production successor for faster, workload-aware
  provisioning and broader instance diversity.
- Tune Cluster Autoscaler scan/scale-down settings using production evidence.
- Use separate managed node groups or Karpenter NodePools for system and
  application workloads.
- Evaluate Graviton and Spot capacity with disruption controls for lower cost.
- Derive requests/limits from load tests and production telemetry instead of
  inherited demo values.

### Stateful workloads and data

- Replace in-cluster single-replica demo databases and queues with managed,
  multi-AZ data services after compatibility testing.
- If Kubernetes persistence remains necessary, implement StorageClasses, PVCs,
  snapshots, backups, restore tests, anti-affinity, and application-aware
  replication.
- Define data retention, recovery point objective, and recovery time objective.

### Delivery and GitOps

- Adopt Argo CD or Flux for continuous reconciliation, drift correction, and
  clearer environment promotion.
- Use immutable image digests and an image build/scan/sign/promotion pipeline.
- Add canary or blue-green delivery through Argo Rollouts, Flagger, or ALB
  weighted routing.
- Separate dev, staging, and production values and AWS accounts.

### Security and policy

- Change Trivy findings to a blocking gate after establishing a reviewed
  baseline.
- Scan container images and generate an SBOM; sign images and verify signatures
  at admission.
- Add policy-as-code with Kyverno, Gatekeeper, or AWS-native controls.
- Add secret management through AWS Secrets Manager/External Secrets rather than
  repository or plain Kubernetes secrets.
- Add dependency and IaC policy updates to routine maintenance.

### Observability and operations

- Configure alarm actions and an incident destination.
- Add SLOs, request/error/latency metrics, tracing, and service dashboards.
- Export ALB logs and correlate them with application logs.
- Add synthetic HTTPS checks and alerting for the public hostname.
- Test backup restoration, node replacement, AZ disruption, failed rollouts, and
  disaster recovery.

### Terraform lifecycle

- Move bootstrap state to an organization-controlled backend or HCP Terraform
  if team governance requires it.
- Add scheduled plan-only drift detection and notifications.
- Protect production applies and destroys with reviewed environments and a saved
  plan approval path.
- Keep the application cleanup precondition before environment destroy.

---

## 11. Day 3 evidence checklist

Capture screenshots or command output for the following while the environment
is running:

1. GitHub `Validate` workflow with all jobs visible.
2. Clean or expected Terraform plan summary.
3. EKS cluster overview showing multi-AZ managed nodes in Ready state.
4. `kubectl get pods -n sock-shop -o wide` showing replica and node distribution.
5. `kubectl get hpa,pdb -n sock-shop` before load.
6. The public `https://socks.obadaqaf.com` storefront and valid certificate.
7. The Kubernetes Ingress with its ALB hostname.
8. CloudWatch dashboard with utilization, health, pod count, logs, and alarms.
9. CloudWatch log groups/streams and a representative application query.
10. HPA scale-out during generated load, followed by controlled scale-down.
11. GitHub application deployment summary and successful Helm test.
12. Optional destroy plan and final AWS verification showing the environment is
    removed while bootstrap and repository remain.

For each screenshot, record the date, command/workflow, expected result, and one
sentence explaining which assessment requirement it proves.

---

## 12. Suggested 6-8 slide narrative

1. **Problem and starting point** - archived Sock Shop fork, locally tested
   baseline, assessment requirements.
2. **Target architecture** - Terraform, multi-AZ VPC/EKS, private workers, ALB,
   ACM/Route 53, and CloudWatch.
3. **Infrastructure lifecycle and security** - modules, S3 state, Pod Identity,
   GitHub OIDC, and ownership boundaries.
4. **Application resilience and scaling** - Helm, stateless replicas, PDB,
   topology spread, Metrics Server, HPA 2-4, and node scaling 3-4.
5. **Observability and delivery** - CloudWatch dashboard/logs/alarms plus the
   validation, infrastructure, and application workflows.
6. **Challenges and fixes** - VPC CNI bootstrap, teardown dependencies, OIDC
   subject, runner CIDR/false Helm creates, tag drift.
7. **Trade-offs and production roadmap** - demo cost decisions, stateful
   limitations, Karpenter, GitOps, and security gates.
8. **Live demo and evidence** - HTTPS application, HPA response, CloudWatch,
   repeatable destroy/recreate.

---

## 13. Demo rehearsal sequence

Use a fixed sequence and avoid making architecture changes during the demo:

1. Show the repository structure and requirement matrix.
2. Show a validation run.
3. Show or run an infrastructure plan and explain every non-zero action.
4. Show the cluster nodes and platform controllers.
5. Run the application workflow or show its successful run.
6. Open the HTTPS hostname and certificate details.
7. Show HPAs at baseline, generate repeatable CPU-producing traffic, and watch
   replicas increase.
8. Show the new pod distribution across nodes/zones.
9. Open the CloudWatch dashboard and application log query.
10. Explain cleanup order; perform destroy only if the interview format and time
    allow it.

Prepare fallback evidence for every live step. A successful prerecorded
screenshot or saved command output protects the narrative from cloud provisioning
delays, DNS propagation, HPA stabilization windows, or transient external-image
issues.

---

## 14. Final lessons

- Preserve a known-good application baseline before changing its platform.
- Kubernetes readiness depends on bootstrap add-ons, not only an active control
  plane.
- Design destroy dependencies at the same time as create dependencies.
- Ownership should follow lifecycle: Terraform for platform, Helm for app, AWS
  controllers for app-derived cloud resources.
- Cost optimization must account for pod density and operational headroom, not
  only EC2 CPU and memory.
- A plan can contain multiple unrelated causes; inspect actions rather than
  judging only the total count.
- OIDC and least-privilege workload identity are safer than long-lived keys, but
  exact trust claims and network reachability must both be correct.
- Observability needs a usable UI and queries, not only log delivery.
- Automation should be honest about its layers: HPA scales pods, Cluster
  Autoscaler scales nodes, informational scans are not security gates, and an
  EBS driver is not a backup strategy.
- A concise, rehearsed explanation of trade-offs is often more valuable than
  adding one more tool to an assessment architecture.
