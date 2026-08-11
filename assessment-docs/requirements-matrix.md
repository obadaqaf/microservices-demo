# Requirements traceability

| Assessment requirement | Planned implementation | Status |
| --- | --- | --- |
| Infrastructure as Code | Terraform bootstrap, environment, and reusable modules | Implemented and validated in AWS |
| Compute and networking | Multi-AZ VPC and EKS managed node group | Implemented and validated in AWS |
| Load balancing | AWS Load Balancer Controller, HTTPS ALB Ingress, ACM, and ExternalDNS | Implemented and validated in AWS |
| Storage | Amazon EBS CSI driver and persistent volumes | Driver implemented; application volumes planned |
| High availability | Multi-AZ nodes, multiple replicas, topology spread, and PDBs | Planned |
| Scalability | HPA plus node autoscaling | Planned |
| Automated deployment | Helm releases and GitHub Actions | Application and platform Helm releases implemented; CI planned |
| Monitoring and logging | CloudWatch Observability add-on, alarms, and dashboard | Planned |
| Advanced feature | Security scanning and autoscaling | Planned |
| Documentation | Architecture, runbook, trade-offs, and presentation | In progress |
