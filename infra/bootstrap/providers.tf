provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(
      {
        Environment = "shared"
        ManagedBy   = "Terraform"
        Project     = "sock-shop-assessment"
      },
      var.additional_tags
    )
  }
}
