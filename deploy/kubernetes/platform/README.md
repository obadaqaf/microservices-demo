# EKS platform controllers

The platform layer installs AWS Load Balancer Controller and ExternalDNS as
separate Helm releases in `kube-system`. Terraform owns their Pod Identity IAM
roles and associations. The application chart owns the ALB Ingress.

Pinned versions:

- AWS Load Balancer Controller chart `3.5.0` / app `v3.5.0`
- ExternalDNS chart `1.21.1` / app `0.21.0`

## Install or upgrade

Run after applying the Terraform changes:

```powershell
$vpcId = terraform -chdir=infra/environments/dev output -raw vpc_id

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller `
  --version 3.5.0 `
  --namespace kube-system `
  --values deploy/kubernetes/platform/aws-load-balancer-controller-values.yaml `
  --set-string vpcId=$vpcId `
  --atomic `
  --wait `
  --timeout 10m

helm upgrade --install external-dns external-dns/external-dns `
  --version 1.21.1 `
  --namespace kube-system `
  --values deploy/kubernetes/platform/external-dns-values.yaml `
  --atomic `
  --wait `
  --timeout 10m

helm upgrade --install sock-shop deploy/kubernetes/helm-chart `
  --namespace sock-shop `
  --values deploy/kubernetes/helm-chart/values-aws.yaml `
  --atomic `
  --wait `
  --timeout 15m
```

The ALB controller discovers the issued ACM certificate from the Ingress host.
ExternalDNS creates `sock-shop.obadaqaf.com` as an alias to the ALB.

## Verify

```powershell
kubectl get deployment -n kube-system aws-load-balancer-controller external-dns
kubectl get ingress -n sock-shop
kubectl describe ingress -n sock-shop sock-shop-socks-ingress
Resolve-DnsName sock-shop.obadaqaf.com
curl.exe -I https://sock-shop.obadaqaf.com
```

## Teardown order

Delete the application Ingress while both controllers are still running so they
can remove the ALB, target groups, security groups, and Route 53 records:

```powershell
helm uninstall sock-shop --namespace sock-shop --wait
kubectl wait --for=delete ingress/sock-shop-socks-ingress --namespace sock-shop --timeout=10m

helm uninstall external-dns --namespace kube-system --wait
helm uninstall aws-load-balancer-controller --namespace kube-system --wait
```

After AWS load-balancing resources are gone, destroy the Terraform environment.
