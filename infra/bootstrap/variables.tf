variable "aws_region" {
  description = "AWS Region that stores the Terraform state bucket."
  type        = string
  default     = "eu-central-1"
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
