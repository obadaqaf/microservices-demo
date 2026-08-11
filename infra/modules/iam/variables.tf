variable "name" {
  description = "Name prefix for IAM resources."
  type        = string
}

variable "route53_zone_id" {
  description = "Route 53 hosted zone managed by ExternalDNS."
  type        = string
}

variable "tags" {
  description = "Tags applied to IAM resources."
  type        = map(string)
  default     = {}
}
