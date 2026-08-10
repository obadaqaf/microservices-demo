output "cluster_role_arn" {
  description = "ARN of the EKS control plane IAM role."
  value       = aws_iam_role.eks_cluster.arn

  depends_on = [aws_iam_role_policy_attachment.eks_cluster]
}

output "node_role_arn" {
  description = "ARN of the EKS managed node IAM role."
  value       = aws_iam_role.eks_node.arn

  depends_on = [aws_iam_role_policy_attachment.eks_node]
}

output "vpc_cni_role_arn" {
  description = "ARN used by the VPC CNI through EKS Pod Identity."
  value       = aws_iam_role.vpc_cni.arn

  depends_on = [aws_iam_role_policy_attachment.vpc_cni]
}

output "ebs_csi_role_arn" {
  description = "ARN used by the EBS CSI driver through EKS Pod Identity."
  value       = aws_iam_role.ebs_csi.arn

  depends_on = [aws_iam_role_policy_attachment.ebs_csi]
}
