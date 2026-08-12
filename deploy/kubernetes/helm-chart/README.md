# Sock Shop Helm chart

This chart packages the locally tested `complete-demo.yaml` application for a
repeatable Helm deployment. The baseline keeps the tested single-replica,
ephemeral-database behavior. `values-aws.yaml` adds the internet-facing ALB
Ingress and a high-availability profile while keeping the front-end Service
private as ClusterIP.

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
  --rollback-on-failure `
  --wait `
  --timeout 15m
```

`--rollback-on-failure` removes a failed first installation or rolls a failed
upgrade back, which prevents a partial Helm release from being left behind.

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
  --rollback-on-failure `
  --wait `
  --timeout 20m
```

This creates `https://socks.obadaqaf.com`. See
deploy/kubernetes/platform/README.md for the controller prerequisites and safe
teardown order.

## AWS high-availability profile

`values-aws.yaml` enables the shared `highAvailability` settings for the eight
stateless services: front-end, carts, catalogue, orders, payment, queue-master,
shipping, and user.

- HPA maintains 2-4 replicas using a 70% CPU target. Memory scaling is
  available as an opt-in setting because the legacy Java services consume more
  than 80% of their small memory requests while idle.
- PDB keeps at least one replica available during voluntary disruptions.
- Topology spread constraints prefer distribution across zones and nodes.
- A five-minute scale-down stabilization window reduces replica flapping.

Database, Redis, and RabbitMQ Deployments intentionally remain single-replica;
duplicating these legacy stateful workloads without replication configuration
would not provide safe data high availability.

Verify after deployment:

```powershell
kubectl top nodes
kubectl get deployment,hpa,pdb --namespace sock-shop
kubectl get pods --namespace sock-shop -o wide
```

Metrics Server supplies HPA resource metrics and is installed by Terraform.
HPA can add pods only while node capacity is available; automated EC2 node
scaling is a separate platform task.

## Remove the application

Remove Helm-managed resources before destroying EKS:

```powershell
helm uninstall sock-shop --namespace sock-shop --wait
kubectl delete namespace sock-shop --ignore-not-found=true
```

Namespace deletion is separate because Helm does not own namespaces created
with `--create-namespace`.
