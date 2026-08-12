resource "aws_eks_access_entry" "github_actions" {
  for_each = var.github_actions_deploy_role_arn == null ? {} : {
    github_actions = var.github_actions_deploy_role_arn
  }

  cluster_name  = module.eks.cluster_name
  principal_arn = each.value
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "github_actions_cluster_admin" {
  for_each = aws_eks_access_entry.github_actions

  cluster_name  = module.eks.cluster_name
  principal_arn = each.value.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}
