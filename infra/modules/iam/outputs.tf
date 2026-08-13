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

output "aws_load_balancer_controller_role_arn" {
  description = "Pod Identity role ARN for AWS Load Balancer Controller."
  value       = aws_iam_role.aws_load_balancer_controller.arn

  depends_on = [aws_iam_role_policy_attachment.aws_load_balancer_controller]
}

output "external_dns_role_arn" {
  description = "Pod Identity role ARN for ExternalDNS."
  value       = aws_iam_role.external_dns.arn

  depends_on = [aws_iam_role_policy_attachment.external_dns]
}

output "cluster_autoscaler_role_arn" {
  description = "Pod Identity role ARN for Kubernetes Cluster Autoscaler."
  value       = aws_iam_role.cluster_autoscaler.arn

  depends_on = [aws_iam_role_policy_attachment.cluster_autoscaler]
}

output "cloudwatch_observability_role_arn" {
  description = "Pod Identity role ARN for the CloudWatch Observability EKS add-on."
  value       = aws_iam_role.cloudwatch_observability.arn

  depends_on = [aws_iam_role_policy_attachment.cloudwatch_observability]
}
