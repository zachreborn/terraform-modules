mock_provider "aws" {
  mock_resource "aws_organizations_organization" {
    defaults = {
      id = "o-abc123def4"
    }
  }
}

run "approved_endpoint_can_depend_on_the_organization" {
  command = plan

  module {
    source = "./tests/fixtures/network_dependency"
  }

  assert {
    condition     = output.organization_id == "o-abc123def4"
    error_message = "Organization-dependent endpoints must not create a network-policy validation cycle."
  }
}
