# Offline configuration evidence only; no AWS calls or negotiated-KEX proof.
mock_provider "aws" {}

variables {
  name       = "pq-api"
  stage_name = "prod"
}

run "standard_basic" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    endpoint_access_mode     = "BASIC"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = local.deployment_components.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && local.deployment_components.endpoint_access_mode == "BASIC"
    error_message = "Deployment components must contain exact effective execute-api policy/mode."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment == sha1(jsonencode(local.deployment_components))
    error_message = "Real deployment trigger must hash its complete components."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { rest_api_security_policy = "TLS_1_0" })))
    error_message = "Changing effective policy must change deployment detection."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { endpoint_access_mode = "STRICT" })))
    error_message = "Changing effective mode must change deployment detection."
  }
}

run "fips_basic" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09"
    endpoint_access_mode     = "BASIC"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = local.deployment_components.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_FIPS_PFS_PQ_2025_09" && local.deployment_components.endpoint_access_mode == "BASIC"
    error_message = "Deployment components must contain exact effective execute-api policy/mode."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment == sha1(jsonencode(local.deployment_components))
    error_message = "Real deployment trigger must hash its complete components."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { rest_api_security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" })))
    error_message = "Changing effective policy must change deployment detection."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { endpoint_access_mode = "STRICT" })))
    error_message = "Changing effective mode must change deployment detection."
  }
}

run "standard_strict" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    endpoint_access_mode     = "STRICT"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "STRICT"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "STRICT"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = local.deployment_components.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && local.deployment_components.endpoint_access_mode == "STRICT"
    error_message = "Deployment components must contain exact effective execute-api policy/mode."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment == sha1(jsonencode(local.deployment_components))
    error_message = "Real deployment trigger must hash its complete components."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { rest_api_security_policy = "TLS_1_0" })))
    error_message = "Changing effective policy must change deployment detection."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { endpoint_access_mode = "BASIC" })))
    error_message = "Changing effective mode must change deployment detection."
  }
}

run "legacy_rollback" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "TLS_1_0"
  }
  assert {
    condition     = output.rest_api_security_policy == "TLS_1_0" && output.endpoint_access_mode == null
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "TLS_1_0" && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = local.deployment_components.rest_api_security_policy == "TLS_1_0" && local.deployment_components.endpoint_access_mode == null
    error_message = "Deployment components must contain exact effective execute-api policy/mode."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment == sha1(jsonencode(local.deployment_components))
    error_message = "Real deployment trigger must hash its complete components."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { rest_api_security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" })))
    error_message = "Changing effective policy must change deployment detection."
  }
  assert {
    condition     = aws_api_gateway_deployment.this.triggers.redeployment != sha1(jsonencode(merge(local.deployment_components, { endpoint_access_mode = "BASIC" })))
    error_message = "Changing effective mode must change deployment detection."
  }
}

run "typed_openapi_enhanced" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    body                     = "{\"openapi\": \"3.0.1\", \"info\": {\"title\": \"test\", \"version\": \"1\"}, \"paths\": {}, \"x-amazon-apigateway-security-policy\": \"TLS_1_0\", \"x-amazon-apigateway-endpoint-access-mode\": \"STRICT\"}"
  }
  assert {
    condition     = output.rest_api_security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && output.endpoint_access_mode == "BASIC"
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" && aws_api_gateway_rest_api.this.endpoint_access_mode == "BASIC"
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = jsondecode(aws_api_gateway_rest_api.this.body)["x-amazon-apigateway-security-policy"] == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    error_message = "Typed policy must own the actual JSON sent to PutRestApi."
  }
  assert {
    condition     = jsondecode(aws_api_gateway_rest_api.this.body).info.title == "test" && jsondecode(aws_api_gateway_rest_api.this.body).openapi == "3.0.1" && jsondecode(aws_api_gateway_rest_api.this.body).paths == jsondecode("{}")
    error_message = "Body normalization must preserve unrelated OpenAPI data."
  }
  assert {
    condition     = local.deployment_components.body == aws_api_gateway_rest_api.this.body
    error_message = "Deployment detection includes the actual normalized OpenAPI body."
  }
  assert {
    condition     = jsondecode(aws_api_gateway_rest_api.this.body)["x-amazon-apigateway-endpoint-access-mode"] == "BASIC"
    error_message = "Typed access mode overrides conflicting OpenAPI extension."
  }
}

run "typed_openapi_legacy" {
  command = plan
  variables {
    endpoint_configuration   = { types = ["REGIONAL"] }
    rest_api_security_policy = "TLS_1_0"
    body                     = "{\"openapi\": \"3.0.1\", \"info\": {\"title\": \"test\", \"version\": \"1\"}, \"paths\": {}, \"x-amazon-apigateway-security-policy\": \"TLS_1_0\", \"x-amazon-apigateway-endpoint-access-mode\": \"STRICT\"}"
  }
  assert {
    condition     = output.rest_api_security_policy == "TLS_1_0" && output.endpoint_access_mode == null
    error_message = "Execute-api policy and normalized access mode must match exactly."
  }
  assert {
    condition     = output.domain_security_policy == null && output.domain_endpoint_access_mode == null
    error_message = "Independent custom-domain policy and normalized access mode must match exactly."
  }
  assert {
    condition     = aws_api_gateway_rest_api.this.security_policy == "TLS_1_0" && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Provider API arguments must match typed effective configuration."
  }
  assert {
    condition     = jsondecode(aws_api_gateway_rest_api.this.body)["x-amazon-apigateway-security-policy"] == "TLS_1_0"
    error_message = "Typed policy must own the actual JSON sent to PutRestApi."
  }
  assert {
    condition     = jsondecode(aws_api_gateway_rest_api.this.body).info.title == "test" && jsondecode(aws_api_gateway_rest_api.this.body).openapi == "3.0.1" && jsondecode(aws_api_gateway_rest_api.this.body).paths == jsondecode("{}")
    error_message = "Body normalization must preserve unrelated OpenAPI data."
  }
  assert {
    condition     = local.deployment_components.body == aws_api_gateway_rest_api.this.body
    error_message = "Deployment detection includes the actual normalized OpenAPI body."
  }
  assert {
    condition     = !contains(keys(jsondecode(aws_api_gateway_rest_api.this.body)), "x-amazon-apigateway-endpoint-access-mode") && aws_api_gateway_rest_api.this.endpoint_access_mode == null
    error_message = "Legacy rollback must remove body mode extension and provider mode argument, never configure empty mode."
  }
}
