# Mock only computed service attributes; policy selection and wiring remain real.
mock_provider "aws" {
  mock_resource "aws_api_gateway_rest_api" {
    defaults = {
      id               = "api123"
      root_resource_id = "root123"
      execution_arn    = "arn:aws:execute-api:us-east-1:123456789012:api123"
      created_date     = "2026-12-19T00:00:00Z"
    }
  }
  mock_resource "aws_api_gateway_deployment" {
    defaults = {
      id = "deployment123"
    }
  }
  mock_resource "aws_api_gateway_stage" {
    defaults = {
      id            = "stage123"
      arn           = "arn:aws:apigateway:us-east-1::/restapis/api123/stages/prod"
      execution_arn = "arn:aws:execute-api:us-east-1:123456789012:api123/prod"
      invoke_url    = "https://api123.execute-api.us-east-1.amazonaws.com/prod"
    }
  }
}

run "existing_api_stage_outputs_and_relationships_are_preserved" {
  command = apply

  variables {
    name       = "pq-api"
    stage_name = "prod"
  }

  assert {
    condition = (
      output.api_id == "api123" &&
      output.api_name == "pq-api" &&
      output.root_resource_id == "root123" &&
      output.created_date == "2026-12-19T00:00:00Z" &&
      output.execution_arn == "arn:aws:execute-api:us-east-1:123456789012:api123"
    )
    error_message = "Existing API identity and metadata output values must remain unchanged."
  }
  assert {
    condition = (
      output.deployment_id == "deployment123" &&
      output.stage_id == "stage123" &&
      output.stage_name == "prod" &&
      output.stage_arn == "arn:aws:apigateway:us-east-1::/restapis/api123/stages/prod" &&
      output.stage_execution_arn == "arn:aws:execute-api:us-east-1:123456789012:api123/prod" &&
      output.stage_invoke_url == "https://api123.execute-api.us-east-1.amazonaws.com/prod"
    )
    error_message = "Existing deployment and stage output values must remain unchanged."
  }
  assert {
    condition = (
      aws_api_gateway_deployment.this.rest_api_id == output.api_id &&
      aws_api_gateway_stage.this.rest_api_id == output.api_id &&
      aws_api_gateway_stage.this.deployment_id == output.deployment_id &&
      output.rest_api_security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE" &&
      output.endpoint_access_mode == "BASIC" &&
      output.domain_security_policy == null &&
      output.domain_endpoint_access_mode == null
    )
    error_message = "New policy configuration must preserve API/deployment/stage relationships and absent-domain outputs."
  }
}
