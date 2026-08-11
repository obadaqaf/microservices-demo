variable "domain_name" {
  description = "Fully qualified application domain name covered by the ACM certificate."
  type        = string

  validation {
    condition     = length(trimspace(var.domain_name)) > 0
    error_message = "domain_name must not be empty."
  }
}

variable "route53_zone_id" {
  description = "ID of the public Route 53 hosted zone used for DNS validation."
  type        = string

  validation {
    condition     = can(regex("^Z[A-Z0-9]+$", var.route53_zone_id))
    error_message = "route53_zone_id must be a Route 53 hosted zone ID such as Z1234567890ABC."
  }
}

variable "tags" {
  description = "Tags applied to ACM resources."
  type        = map(string)
  default     = {}
}
