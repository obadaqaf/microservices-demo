output "certificate_arn" {
  description = "ARN of the validated ACM certificate."
  value       = aws_acm_certificate_validation.this.certificate_arn
}

output "domain_name" {
  description = "Application domain covered by the certificate."
  value       = aws_acm_certificate.this.domain_name
}
