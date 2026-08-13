# EKS platform services

The platform layer installs AWS Load Balancer Controller, ExternalDNS, Metrics
Server, and Cluster Autoscaler as separate Helm releases in `kube-system`.
Terraform owns the releases and their Pod Identity IAM roles and associations.
The independently deployed application chart owns the ALB Ingress and HPAs.

The AWS application values annotate the demo database and RabbitMQ pods as
unsafe for voluntary autoscaler eviction. This reduces accidental data loss
from scale-down because those components still use ephemeral storage; it is not
a substitute for StatefulSets, persistent volumes, backups, or managed data
services in production.

Pinned versions:

- AWS Load Balancer Controller chart `3.5.0` / app `v3.5.0`
- ExternalDNS chart `1.21.1` / app `0.21.0`
- Metrics Server chart `3.13.1` / app `0.8.1`
- Cluster Autoscaler chart `9.59.0`; the image tag is derived from the actual EKS
  Kubernetes minor version because cross-minor versions are unsupported

## Install or upgrade the platform

Terraform installs or upgrades all four platform releases as part of the normal
environment apply:

```powershell
terraform -chdir=infra/environments/dev plan `
  -var-file=assessment.tfvars.json `
  -out=environment.tfplan

terraform -chdir=infra/environments/dev apply environment.tfplan
```

The application remains a separate Helm lifecycle. Deploy it only after the
Terraform apply has completed:

```powershell
helm upgrade --install sock-shop deploy/kubernetes/helm-chart `
  --namespace sock-shop `
  --create-namespace `
  --values deploy/kubernetes/helm-chart/values-aws.yaml `
  --atomic `
  --wait `
  --timeout 20m
```

The ALB controller discovers the issued ACM certificate from the Ingress host.
ExternalDNS creates `socks.obadaqaf.com` as an alias to the ALB.

## Verify

```powershell
kubectl get deployment -n kube-system aws-load-balancer-controller external-dns
kubectl get deployment -n kube-system metrics-server
kubectl get deployment -n kube-system cluster-autoscaler
kubectl top nodes
kubectl logs -n kube-system deployment/cluster-autoscaler --tail=100
kubectl get ingress -n sock-shop
kubectl describe ingress -n sock-shop sock-shop-socks-ingress
Resolve-DnsName socks.obadaqaf.com
curl.exe -I https://socks.obadaqaf.com
```

## Teardown order

Delete the application Ingress while both controllers are still running so they
can remove the ALB, target groups, security groups, and Route 53 records:

```powershell
helm uninstall sock-shop --namespace sock-shop --wait
kubectl wait --for=delete ingress/sock-shop-socks-ingress --namespace sock-shop --timeout=10m
```

After AWS load-balancing resources are gone, run `terraform destroy`. Terraform
removes the controller Helm releases before it removes their EKS cluster. Do not
uninstall the platform releases manually because Terraform owns them.
