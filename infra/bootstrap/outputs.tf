output "state_bucket_name" {
  description = "Name of the S3 bucket used by Terraform backends."
  value       = aws_s3_bucket.terraform_state.id
}

output "state_bucket_arn" {
  description = "ARN of the S3 bucket used by Terraform backends."
  value       = aws_s3_bucket.terraform_state.arn
}

output "github_actions_deploy_role_arn" {
  description = "IAM role assumed by the GitHub Actions dev deployment workflow."
  value       = aws_iam_role.github_actions_deploy.arn
}

output "github_actions_subject" {
  description = "Exact GitHub OIDC subject trusted by the deployment role."
  value       = local.github_actions_subject
}
