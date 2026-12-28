mock_provider "aws" {
  mock_resource "aws_organizations_organization" {
    defaults = {
      id = "o-abc123def4"
    }
  }
}

run "wrapper_endpoint_can_depend_on_organization_id" {
  command = plan

  module {
    source = "./tests/fixtures/network_dependency"
  }

  assert {
    condition     = output.organization_id == "o-abc123def4"
    error_message = "The composed wrapper must support organization-dependent approved endpoints."
  }
}
