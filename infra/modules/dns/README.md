# DNS and ACM module

Requests a public ACM certificate and validates it using records in an existing
public Route 53 hosted zone. ExternalDNS owns the application alias that points
the hostname to the ALB; Terraform only owns certificate-validation records.
