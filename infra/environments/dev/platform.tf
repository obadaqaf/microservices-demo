resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.5.0"

  values = [
    file("${path.root}/../../../deploy/kubernetes/platform/aws-load-balancer-controller-values.yaml"),
    yamlencode({
      vpcId = module.network.vpc_id
    })
  ]

  atomic          = true
  cleanup_on_fail = true
  wait            = true
  timeout         = 600

  depends_on = [
    module.eks,
    aws_eks_access_policy_association.github_actions_cluster_admin
  ]
}

resource "helm_release" "external_dns" {
  name       = "external-dns"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  version    = "1.21.1"

  values = [
    file("${path.root}/../../../deploy/kubernetes/platform/external-dns-values.yaml")
  ]

  atomic          = true
  cleanup_on_fail = true
  wait            = true
  timeout         = 600

  depends_on = [
    module.eks,
    aws_eks_access_policy_association.github_actions_cluster_admin
  ]
}

resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.13.1"

  values = [
    file("${path.root}/../../../deploy/kubernetes/platform/metrics-server-values.yaml")
  ]

  atomic          = true
  cleanup_on_fail = true
  wait            = true
  timeout         = 600

  depends_on = [
    module.eks,
    aws_eks_access_policy_association.github_actions_cluster_admin
  ]
}

resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  namespace  = "kube-system"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = "9.59.0"

  values = [
    file("${path.root}/../../../deploy/kubernetes/platform/cluster-autoscaler-values.yaml"),
    yamlencode({
      autoDiscovery = {
        clusterName = module.eks.cluster_name
      }
      awsRegion = var.aws_region
      image = {
        # Cluster Autoscaler supports the same Kubernetes minor as the cluster.
        tag = "v${module.eks.cluster_version}.0"
      }
    })
  ]

  atomic          = true
  cleanup_on_fail = true
  wait            = true
  timeout         = 600

  depends_on = [
    module.eks,
    aws_eks_access_policy_association.github_actions_cluster_admin
  ]
}
