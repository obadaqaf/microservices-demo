data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name_prefix = join("-", [var.project_name, var.environment])
  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    var.availability_zone_count
  )

  common_tags = merge(
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = var.project_name
    },
    var.additional_tags
  )
}

# Module composition is added incrementally during Day 1:
# network -> IAM -> EKS -> observability.
