variable "name" {
  description = "Name prefix for network resources."
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 CIDR assigned to the VPC."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR."
  }
}

variable "availability_zones" {
  description = "Availability zones in which to create subnets."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "At least two availability zones are required."
  }
}

variable "enable_nat_gateway_per_az" {
  description = "Create one NAT gateway in each AZ. Disable to use a single lower-cost NAT gateway."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to network resources."
  type        = map(string)
  default     = {}
}
