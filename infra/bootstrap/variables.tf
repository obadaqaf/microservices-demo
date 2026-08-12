variable "aws_region" {
  description = "AWS Region that stores the Terraform state bucket."
  type        = string
  default     = "eu-west-1"
}

variable "state_bucket_name" {
  description = "Globally unique name for the Terraform state S3 bucket."
  type        = string

  validation {
    condition     = length(var.state_bucket_name) >= 3 && length(var.state_bucket_name) <= 63
    error_message = "state_bucket_name must contain between 3 and 63 characters."
  }
}

variable "additional_tags" {
  description = "Additional tags applied to all bootstrap resources."
  type        = map(string)
  default     = {}
}

variable "github_repository" {
  description = "GitHub repository allowed to assume the deployment role, in owner/name format."
  type        = string
  default     = "obadaqaf/microservices-demo"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must use owner/name format."
  }
}

variable "github_repository_owner_id" {
  description = "Immutable numeric GitHub ID of the repository owner used in OIDC subject claims."
  type        = string
  default     = "50322336"

  validation {
    condition     = can(regex("^[0-9]+$", var.github_repository_owner_id))
    error_message = "github_repository_owner_id must contain only digits."
  }
}

variable "github_repository_id" {
  description = "Immutable numeric GitHub repository ID used in OIDC subject claims."
  type        = string
  default     = "1329617813"

  validation {
    condition     = can(regex("^[0-9]+$", var.github_repository_id))
    error_message = "github_repository_id must contain only digits."
  }
}

variable "github_environment" {
  description = "GitHub environment whose workflows may assume the deployment role."
  type        = string
  default     = "dev"
}

variable "github_actions_role_name" {
  description = "Name of the IAM role assumed by the GitHub Actions deployment workflow."
  type        = string
  default     = "sock-shop-github-actions-deploy"
}

variable "environment_state_key" {
  description = "S3 object key used by the deployable environment's Terraform state."
  type        = string
  default     = "sock-shop/dev/terraform.tfstate"
}
