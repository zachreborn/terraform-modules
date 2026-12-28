# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "api_edge_rejects_regional_policy" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["EDGE"] }
    rest_api_security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
  }
  expect_failures = [aws_api_gateway_rest_api.this]
}

run "api_regional_rejects_edge_policy" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "SecurityPolicy_TLS12_PFS_2025_EDGE"
  }
  expect_failures = [aws_api_gateway_rest_api.this]
}

run "api_private_rejects_edge_policy" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["PRIVATE"] }
    rest_api_security_policy = "SecurityPolicy_TLS12_PFS_2025_EDGE"
  }
  expect_failures = [aws_api_gateway_rest_api.this]
}

run "api_edge_rejects_legacy_tls12" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["EDGE"] }
    rest_api_security_policy = "TLS_1_2"
  }
  expect_failures = [aws_api_gateway_rest_api.this]
}

run "api_private_rejects_legacy_tls10" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["PRIVATE"] }
    rest_api_security_policy = "TLS_1_0"
  }
  expect_failures = [aws_api_gateway_rest_api.this]
}

run "domain_edge_rejects_regional_policy" {
  command = plan
  variables {
    endpoint_configuration_types = ["EDGE"]
    security_policy              = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}

run "domain_regional_rejects_edge_policy" {
  command = plan
  variables {
    endpoint_configuration_types = ["REGIONAL"]
    security_policy              = "SecurityPolicy_TLS12_PFS_2025_EDGE"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}

run "domain_private_rejects_edge_policy" {
  command = plan
  variables {
    endpoint_configuration_types = ["PRIVATE"]
    security_policy              = "SecurityPolicy_TLS12_PFS_2025_EDGE"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}

run "domain_regional_rejects_legacy_tls10" {
  command = plan
  variables {
    endpoint_configuration_types = ["REGIONAL"]
    security_policy              = "TLS_1_0"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}

run "domain_private_rejects_legacy_tls10" {
  command = plan
  variables {
    endpoint_configuration_types = ["PRIVATE"]
    security_policy              = "TLS_1_0"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  expect_failures = [aws_api_gateway_domain_name.this]
}
