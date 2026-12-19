# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "enhanced_mtls_rejected_on_domain" {
  command = plan
  variables {
    domain_name     = "api.example.com"
    certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    enable_mtls     = true
    bucket_name     = "truststore-example"
    security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}

run "mtls_requires_regional_not_edge" {
  command = plan
  variables {
    endpoint_configuration_types = ["EDGE"]
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    enable_mtls                  = true
    bucket_name                  = "truststore-example"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}

run "mtls_requires_regional_not_private" {
  command = plan
  variables {
    endpoint_configuration_types = ["PRIVATE"]
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    enable_mtls                  = true
    bucket_name                  = "truststore-example"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}
