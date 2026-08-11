# EKS platform controllers

The platform layer installs AWS Load Balancer Controller and ExternalDNS as
separate Helm releases in `kube-system`. Terraform owns the releases, Pod
Identity IAM roles, and associations. The independently deployed application
chart owns the ALB Ingress.

Pinned versions:

- AWS Load Balancer Controller chart `3.5.0` / app `v3.5.0`
- ExternalDNS chart `1.21.1` / app `0.21.0`

## Install or upgrade the platform

Terraform installs or upgrades both controller releases as part of the normal
environment apply:

```powershell
terraform -chdir=infra/environments/dev plan `
  -var-file=terraform.tfvars `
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
  --timeout 15m
```

The ALB controller discovers the issued ACM certificate from the Ingress host.
ExternalDNS creates `socks.obadaqaf.com` as an alias to the ALB.

## Verify

```powershell
kubectl get deployment -n kube-system aws-load-balancer-controller external-dns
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
uninstall the two platform releases manually because Terraform owns them.
