output "name_prefix" {
  description = "Prefix that will be applied to environment resources."
  value       = local.name_prefix
}

output "availability_zones" {
  description = "Availability zones selected for the environment."
  value       = local.availability_zones
}
