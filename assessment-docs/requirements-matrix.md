# Requirements traceability

| Assessment requirement | Implementation | Status |
| --- | --- | --- |
| Infrastructure as Code | Terraform bootstrap, environment, and reusable modules | Implemented and validated in AWS |
| Compute and networking | Multi-AZ VPC and EKS managed node group | Implemented and validated in AWS |
| Load balancing | AWS Load Balancer Controller, HTTPS ALB Ingress, ACM, and ExternalDNS | Implemented and validated in AWS |
| Storage | Amazon EBS CSI driver capability | Driver implemented; legacy application storage remains ephemeral by design |
| High availability | Multi-AZ nodes, multiple replicas, topology spread, and PDBs | Implemented and validated in AWS |
| Scalability | HPA plus node autoscaling | HPA/Metric Server validated with the prior ceiling of 3 and the final ceiling of 4 passes Helm validation; Cluster Autoscaler deployed and decision logs captured, but no node scale-out event is included in the final evidence |
| Automated deployment | Terraform-managed platform Helm releases, independent application Helm release, and GitHub Actions | Separate validation, infrastructure, and application workflows implemented and exercised |
| Monitoring and logging | CloudWatch Observability add-on, Container Insights logs/metrics, alarms, and dashboard | Implemented and validated through the AWS console and workflow checks |
| Advanced feature | Security scanning and autoscaling | CPU HPA and Cluster Autoscaler chain implemented; Trivy configuration/secret scan is informational and not yet blocking |
| Documentation | Architecture, runbook, trade-offs, recap, evidence catalogue, and presentation | Complete in the submission branch |
