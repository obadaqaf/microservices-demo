# Deployment evidence catalogue

These screenshots were captured from the working assessment environment before
it was destroyed to stop AWS costs. Together they demonstrate the platform,
application, availability controls, autoscaling configuration, observability,
security scanning, and delivery workflows.

Screenshots are supporting evidence, not the source of truth. The Terraform,
Helm, and workflow files in the repository remain the reproducible
implementation.

## Public access and AWS platform

| Evidence | What it demonstrates |
| --- | --- |
| [working_app.png](working_app.png) | Sock Shop was reachable through the public HTTPS endpoint. |
| [ALB.png](ALB.png) | The AWS Application Load Balancer and its active target path were created from the Kubernetes Ingress. |
| [nodes.png](nodes.png) | The EKS managed worker nodes were registered and healthy. |
| [node_a.png](node_a.png) and [node_b.png](node_b.png) | Workers were distributed across two availability zones. |

## Application availability and autoscaling

| Evidence | What it demonstrates |
| --- | --- |
| [deployments_1.png](deployments_1.png), [deployments_2.png](deployments_2.png), and [deployments_3.png](deployments_3.png) | Sock Shop Deployments and their expected replica state. |
| [HPAs.png](HPAs.png) | Horizontal Pod Autoscalers exist for the stateless services. |
| [HPA_ex.png](HPA_ex.png) | Detailed HPA configuration and metrics from the deployed validation run. It shows the earlier maximum of 3; the final reviewed Helm configuration raises the ceiling to 4. |
| [PDBs.png](PDBs.png) | Pod Disruption Budgets exist across the replicated services. |
| [PDB_ex.png](PDB_ex.png) | Detailed disruption protection for a representative workload. |

The CloudWatch dashboard evidence below also shows Cluster Autoscaler decision
logs, confirming that the controller was installed and evaluating the cluster.
The final evidence set does **not** contain a three-to-four-node scale-out event,
so the submission claims autoscaler deployment and operation—not a captured
node scale-out demonstration.

## CloudWatch observability

| Evidence | What it demonstrates |
| --- | --- |
| [CW_dashboard.png](CW_dashboard.png) | The Terraform-created operations dashboard with EKS metrics, pod health, logs, and Cluster Autoscaler decisions. |
| [CW_logs.png](CW_logs.png) | Container Insights and EKS log groups/streams receiving data. |
| [CW_insughts.png](CW_insughts.png) | A CloudWatch Logs Insights query over collected workload/platform logs. The filename retains the original capture name. |
| [CW_alarms.png](CW_alarms.png) | Terraform-created node health, CPU, and memory alarms. |

## CI/CD and security automation

| Evidence | What it demonstrates |
| --- | --- |
| [Workflows.png](Workflows.png) | Separate validation, infrastructure, and application deployment workflows. |
| [validate_workflow.png](validate_workflow.png) | Successful Terraform, Helm/Kubernetes, security, and workflow validation jobs. |
| [terraform_workflow.png](terraform_workflow.png) | The Terraform infrastructure workflow and reviewed plan/apply path. |
| [trivy.png](trivy.png) | Trivy configuration and secret scanning is included. It is intentionally informational rather than a blocking gate. |

## Submission notes

- The environment hostname was `socks.obadaqaf.com` in `eu-west-1`.
- The Route 53 hosted zone and bootstrap state/OIDC resources have separate
  lifecycles from the short-lived EKS environment.
- No credentials, private keys, Terraform plans, or Terraform state files are
  intentionally included in this evidence directory.
- Live cloud availability is not required to review the submitted code and
  screenshots; the deployment runbook explains how to recreate it.
