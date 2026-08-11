# Sock Shop Helm chart

This chart packages the locally tested `complete-demo.yaml` application for a
repeatable Helm deployment. The baseline keeps the tested single-replica,
ephemeral-database behavior. `values-aws.yaml` adds the internet-facing ALB
Ingress while keeping the front-end Service private as ClusterIP.

## Prerequisites

- A healthy EKS cluster and managed node group.
- `kubectl` configured for `sock-shop-dev`.
- Helm 3 or newer.

Verify the target before installing:

```powershell
kubectl config current-context
kubectl get nodes
```

## Install or upgrade

Run from the repository root:

```powershell
helm upgrade --install sock-shop deploy/kubernetes/helm-chart `
  --namespace sock-shop `
  --create-namespace `
  --atomic `
  --wait `
  --timeout 15m
```

`--atomic` removes a failed first installation or rolls a failed upgrade back,
which prevents a partial Helm release from being left behind.

Check the release and application:

```powershell
helm status sock-shop --namespace sock-shop
kubectl get pods,services --namespace sock-shop
helm test sock-shop --namespace sock-shop --logs
```

The baseline does not expose an internet-facing endpoint. Open it locally:

```powershell
kubectl port-forward --namespace sock-shop service/front-end 8080:80
```

Browse to `http://localhost:8080`.

## AWS HTTPS endpoint

After Terraform and the platform controllers have been deployed, apply the AWS
overlay:

```powershell
helm upgrade --install sock-shop deploy/kubernetes/helm-chart `
  --namespace sock-shop `
  --create-namespace `
  --values deploy/kubernetes/helm-chart/values-aws.yaml `
  --atomic `
  --wait `
  --timeout 15m
```

This creates `https://sock-shop.obadaqaf.com`. See
deploy/kubernetes/platform/README.md for the controller prerequisites and safe
teardown order.

## Remove the application

Remove Helm-managed resources before destroying EKS:

```powershell
helm uninstall sock-shop --namespace sock-shop --wait
kubectl delete namespace sock-shop --ignore-not-found=true
```

Namespace deletion is separate because Helm does not own namespaces created
with `--create-namespace`.
