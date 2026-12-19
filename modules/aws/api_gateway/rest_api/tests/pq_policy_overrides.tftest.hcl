# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "explicit_released_policy_1" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    security_policy              = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_2" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09"
    security_policy              = "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_3" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_3_2025_09"
    security_policy              = "SecurityPolicy_TLS13_1_3_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_3_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_3_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_3_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_3_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_4" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_3_FIPS_2025_09"
    security_policy              = "SecurityPolicy_TLS13_1_3_FIPS_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_3_FIPS_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_3_FIPS_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_3_FIPS_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_3_FIPS_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_5" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_2_FIPS_PQ_2025_09"
    security_policy              = "SecurityPolicy_TLS13_1_2_FIPS_PQ_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PQ_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_6" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_2_PQ_2025_09"
    security_policy              = "SecurityPolicy_TLS13_1_2_PQ_2025_09"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_PQ_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_7" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_1_2_2021_06"
    security_policy              = "SecurityPolicy_TLS13_1_2_2021_06"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_2021_06" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_2021_06" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_2021_06" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_2021_06" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_8" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["EDGE"] }
    endpoint_configuration_types = ["EDGE"]
    rest_api_security_policy     = "SecurityPolicy_TLS12_PFS_2025_EDGE"
    security_policy              = "SecurityPolicy_TLS12_PFS_2025_EDGE"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_9" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["EDGE"] }
    endpoint_configuration_types = ["EDGE"]
    rest_api_security_policy     = "SecurityPolicy_TLS13_2025_EDGE"
    security_policy              = "SecurityPolicy_TLS13_2025_EDGE"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_2025_EDGE" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_2025_EDGE" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_10" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["EDGE"] }
    endpoint_configuration_types = ["EDGE"]
    rest_api_security_policy     = "SecurityPolicy_TLS12_2018_EDGE"
    security_policy              = "SecurityPolicy_TLS12_2018_EDGE"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_2018_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS12_2018_EDGE" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_2018_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS12_2018_EDGE" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_11" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["EDGE"] }
    endpoint_configuration_types = ["EDGE"]
    rest_api_security_policy     = "TLS_1_0"
    security_policy              = "TLS_1_0"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "TLS_1_0" && output.endpoint_access_mode == null
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "TLS_1_0" && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "TLS_1_0" && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "TLS_1_0" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == null
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "explicit_released_policy_12" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
    rest_api_security_policy     = "TLS_1_2"
    security_policy              = "TLS_1_2"
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "TLS_1_2" && output.endpoint_access_mode == null
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "TLS_1_2" && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "TLS_1_2" && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "TLS_1_2" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == null
    error_message = "Explicit policy wins on both provider resources; legacy mode is null, never empty."
  }
}

run "regional_api_legacy_tls10_independent_domain_tls12" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "TLS_1_0"
    domain_name              = "api.example.com"
    certificate_arn          = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    security_policy          = "TLS_1_2"
  }
  assert {
    condition     = output.rest_api_security_policy == "TLS_1_0" && output.endpoint_access_mode == null
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "TLS_1_2" && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "TLS_1_0" && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Provider API arguments must match typed effective configuration."
  }
}

run "private_legacy_tls12" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["PRIVATE"] }
    rest_api_security_policy     = "TLS_1_2"
    endpoint_configuration_types = ["PRIVATE"]
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    security_policy              = "TLS_1_2"
  }
  assert {
    condition     = output.rest_api_security_policy == "TLS_1_2" && output.endpoint_access_mode == null
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "TLS_1_2" && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "TLS_1_2" && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Provider API arguments must match typed effective configuration."
  }
}
