# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "null_api_configuration_preserves_edge_and_no_domain" {
  command = plan
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = var.endpoint_configuration == null && length(aws_api_gateway_domain_name.this) == 0 && length(aws_api_gateway_base_path_mapping.this) == 0
    error_message = "Omitted API endpoint placement remains null with no domain resources."
  }
  assert {
    condition     = output.domain_name == null && output.certificate_arn == null && output.truststore_uri == null
    error_message = "Absent domain and disabled mTLS outputs remain null."
  }
}

run "explicit_null_contextual_selection" {
  command = plan
  variables {
    endpoint_configuration   = null
    rest_api_security_policy = null
    security_policy          = null
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
}

run "independent_regional_api_regional_domain" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["REGIONAL"]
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
    error_message = "Domain resource uses its independent contextual policy."
  }
  assert {
    condition     = tolist(aws_api_gateway_rest_api.this.endpoint_configuration[0].types) == tolist(["REGIONAL"]) && tolist(aws_api_gateway_domain_name.this[0].endpoint_configuration[0].types) == tolist(["REGIONAL"])
    error_message = "Endpoint placement must remain independent and unchanged."
  }
}

run "independent_private_api_private_domain" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["PRIVATE"] }
    endpoint_configuration_types = ["PRIVATE"]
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
    error_message = "Domain resource uses its independent contextual policy."
  }
  assert {
    condition     = tolist(aws_api_gateway_rest_api.this.endpoint_configuration[0].types) == tolist(["PRIVATE"]) && tolist(aws_api_gateway_domain_name.this[0].endpoint_configuration[0].types) == tolist(["PRIVATE"])
    error_message = "Endpoint placement must remain independent and unchanged."
  }
}

run "independent_edge_api_regional_domain" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["EDGE"] }
    endpoint_configuration_types = ["REGIONAL"]
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Domain resource uses its independent contextual policy."
  }
  assert {
    condition     = tolist(aws_api_gateway_rest_api.this.endpoint_configuration[0].types) == tolist(["EDGE"]) && tolist(aws_api_gateway_domain_name.this[0].endpoint_configuration[0].types) == tolist(["REGIONAL"])
    error_message = "Endpoint placement must remain independent and unchanged."
  }
}

run "independent_regional_api_edge_domain" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_configuration_types = ["EDGE"]
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Domain resource uses its independent contextual policy."
  }
  assert {
    condition     = tolist(aws_api_gateway_rest_api.this.endpoint_configuration[0].types) == tolist(["REGIONAL"]) && tolist(aws_api_gateway_domain_name.this[0].endpoint_configuration[0].types) == tolist(["EDGE"])
    error_message = "Endpoint placement must remain independent and unchanged."
  }
}

run "independent_private_api_regional_domain" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["PRIVATE"] }
    endpoint_configuration_types = ["REGIONAL"]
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
    error_message = "Domain resource uses its independent contextual policy."
  }
  assert {
    condition     = tolist(aws_api_gateway_rest_api.this.endpoint_configuration[0].types) == tolist(["PRIVATE"]) && tolist(aws_api_gateway_domain_name.this[0].endpoint_configuration[0].types) == tolist(["REGIONAL"])
    error_message = "Endpoint placement must remain independent and unchanged."
  }
}

run "independent_edge_api_private_domain" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["EDGE"] }
    endpoint_configuration_types = ["PRIVATE"]
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_domain_name.this[0].endpoint_access_mode == "BASIC"
    error_message = "Domain resource uses its independent contextual policy."
  }
  assert {
    condition     = tolist(aws_api_gateway_rest_api.this.endpoint_configuration[0].types) == tolist(["EDGE"]) && tolist(aws_api_gateway_domain_name.this[0].endpoint_configuration[0].types) == tolist(["PRIVATE"])
    error_message = "Endpoint placement must remain independent and unchanged."
  }
}

run "edge_certificate_uses_service_native_argument" {
  command = plan
  variables {
    endpoint_configuration_types = ["EDGE"]
    domain_name                  = "edge.example.com"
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
    condition     = aws_api_gateway_domain_name.this[0].certificate_arn == var.certificate_arn && aws_api_gateway_domain_name.this[0].regional_certificate_arn == null
    error_message = "EDGE routes existing certificate input only to certificate_arn."
  }
}

run "api_strict_domain_basic_execute_api_disabled" {
  command = plan
  variables {
    endpoint_configuration       = { types = ["REGIONAL"] }
    endpoint_access_mode         = "STRICT"
    disable_execute_api_endpoint = true
    domain_name                  = "api.example.com"
    certificate_arn              = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "STRICT"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.domain_endpoint_access_mode == "BASIC"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "STRICT"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.disable_execute_api_endpoint == true
    error_message = "Disabling execute-api remains wired without altering domain policy."
  }
}

run "api_basic_domain_strict" {
  command = plan
  variables {
    endpoint_configuration      = { types = ["REGIONAL"] }
    domain_endpoint_access_mode = "STRICT"
    domain_name                 = "api.example.com"
    certificate_arn             = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.domain_endpoint_access_mode == "STRICT"
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
}

run "mtls_null_policy_preserves_truststore_and_legacy_exception" {
  command = plan
  variables {
    endpoint_configuration = { types = ["REGIONAL"] }
    domain_name            = "api.example.com"
    certificate_arn        = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    security_policy        = null
    enable_mtls            = true
    bucket_name            = "truststore-example"
    mtls_config            = { truststore_key = "ca/truststore.pem", truststore_version = "version-1" }
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "TLS_1_2" && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].endpoint_access_mode == null && aws_api_gateway_domain_name.this[0].regional_certificate_arn == var.certificate_arn && aws_api_gateway_domain_name.this[0].certificate_arn == null
    error_message = "Regional mTLS certificate and omitted access-mode wiring remain exact."
  }
  assert {
    condition     = aws_api_gateway_domain_name.this[0].mutual_tls_authentication[0].truststore_uri == "s3://truststore-example/ca/truststore.pem" && aws_api_gateway_domain_name.this[0].mutual_tls_authentication[0].truststore_version == "version-1" && output.truststore_uri == "s3://truststore-example/ca/truststore.pem" && output.truststore_version == "version-1" && output.mtls_enabled
    error_message = "mTLS truststore and meaningful outputs must be preserved."
  }
}

run "mtls_explicit_legacy_policy" {
  command = plan
  variables {
    domain_name     = "api.example.com"
    certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    enable_mtls     = true
    security_policy = "TLS_1_2"
    bucket_name     = "truststore-example"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == "TLS_1_2" && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
}
