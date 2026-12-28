# Native OpenTofu tests for the direct_connect/connection module. All cases run fully
# offline via `mock_provider`/`mock_resource` -- no real credentials or backend required:
#   tofu init -backend=false && tofu test
#
# See AGENTS.md > Module Design Specifications > Native Test Coverage for the full
# requirement, and modules/aws/organizations/account/tests/ for a worked example.

mock_provider "aws" {
  mock_resource "aws_dx_connection" {
    defaults = {
      id                     = "dxcon-fguhmqlc"
      arn                    = "arn:aws:directconnect:us-east-1:123456789012:dxcon/dxcon-fguhmqlc"
      aws_device             = "EqDC2-1a2b3c4d5e6f"
      has_logical_redundancy = "unknown"
      jumbo_frame_capable    = true
      macsec_capable         = false
      owner_account_id       = "123456789012"
      partner_name           = ""
      port_encryption_status = "Unknown"
      vlan_id                = 100
      tags_all               = {}
    }
  }
}

mock_provider "aws" {
  alias = "reported"
  mock_resource "aws_dx_connection" {
    defaults = {
      id                     = "dxcon-fguhmqlc"
      arn                    = "arn:aws:directconnect:us-east-1:123456789012:dxcon/dxcon-fguhmqlc"
      aws_device             = "EqDC2-1a2b3c4d5e6f"
      has_logical_redundancy = "unknown"
      jumbo_frame_capable    = true
      macsec_capable         = false
      owner_account_id       = "123456789012"
      partner_name           = ""
      port_encryption_status = "Unknown"
      vlan_id                = 100
      tags_all               = {}
      encryption_mode        = "no_encrypt"
      provider_name          = "Example Partner"
    }
  }
}

# Valid baseline: a dedicated connection with only the required arguments must plan.
run "plan_succeeds_with_required_variables" {
  providers = { aws = aws.reported }
  command   = plan

  variables {
    connection_name = "my-dx-connection"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
  }

  assert {
    condition     = aws_dx_connection.this.name == "my-dx-connection"
    error_message = "The connection name should match the connection_name variable."
  }

  assert {
    condition     = aws_dx_connection.this.request_macsec == false
    error_message = "request_macsec should default to false."
  }
}

# MACsec + encryption_mode: a dedicated connection requesting MACsec with an explicit
# encryption_mode must plan successfully.
run "plan_succeeds_with_macsec_and_encryption_mode" {
  command = plan

  variables {
    connection_name = "my-dx-connection"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    request_macsec  = true
    encryption_mode = "should_encrypt"
    provider_name   = "Example Partner"
  }

  assert {
    condition     = aws_dx_connection.this.request_macsec == true
    error_message = "request_macsec should be true when explicitly requested."
  }

  assert {
    condition     = aws_dx_connection.this.encryption_mode == "should_encrypt"
    error_message = "encryption_mode should be forwarded to the resource."
  }

  assert {
    condition     = aws_dx_connection.this.provider_name == "Example Partner"
    error_message = "provider_name should be forwarded to the resource."
  }
}

# Validation failure: encryption_mode must be one of the documented enum values.
run "rejects_invalid_encryption_mode" {
  command = plan

  variables {
    connection_name = "my-dx-connection"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    encryption_mode = "always_encrypt"
  }

  expect_failures = [var.encryption_mode]
}

# Output assertions against the mocked resource values.
run "outputs_are_populated" {
  providers = { aws = aws.reported }
  command   = apply

  variables {
    connection_name = "my-dx-connection"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
  }

  assert {
    condition     = output.id == "dxcon-fguhmqlc"
    error_message = "The id output should match the mocked connection ID."
  }

  assert {
    condition     = output.arn != null
    error_message = "The arn output should be non-null."
  }

  assert {
    condition     = output.owner_account_id == "123456789012"
    error_message = "The owner_account_id output should match the mocked value."
  }

  assert {
    condition     = output.vlan_id == 100
    error_message = "The vlan_id output should match the mocked value."
  }
}

# Do NOT weaken these assertions to force a pass. A failing test is a signal that
# something is wrong in main.tf/variables.tf/outputs.tf -- fix the root cause there.

# Configuration-only tests: mocked reported values do not prove first-create mode enforcement.

run "omitted_mode_is_nullable_and_reported" {
  providers = { aws = aws.reported }
  command   = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
  }

  assert {
    condition     = var.encryption_mode == null && output.encryption_mode == "no_encrypt" && aws_dx_connection.this.skip_destroy == true
    error_message = "Omitted input remains null while Optional+Computed mode reports service configuration and skip_destroy stays true."
  }
}

run "explicit_null_mode_at_non_macsec_speed" {
  providers = { aws = aws.reported }
  command   = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "1Gbps"
    encryption_mode = null
  }

  assert {
    condition     = var.encryption_mode == null && output.encryption_mode == "no_encrypt" && !aws_dx_connection.this.request_macsec
    error_message = "Null remains accepted, 1Gbps remains valid without a request, and reported mode is not null."
  }
}

run "macsec_10gbps" {
  command = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    request_macsec  = true
    encryption_mode = "should_encrypt"
  }

  assert {
    condition     = aws_dx_connection.this.request_macsec && aws_dx_connection.this.bandwidth == "10Gbps" && output.encryption_mode == "should_encrypt"
    error_message = "Supported MACsec bandwidth and explicit mode must be forwarded unchanged."
  }
}

run "macsec_100gbps" {
  command = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "100Gbps"
    request_macsec  = true
    encryption_mode = "must_encrypt"
  }

  assert {
    condition     = aws_dx_connection.this.request_macsec && aws_dx_connection.this.bandwidth == "100Gbps" && output.encryption_mode == "must_encrypt"
    error_message = "Supported MACsec bandwidth and explicit mode must be forwarded unchanged."
  }
}

run "macsec_400gbps" {
  command = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "400Gbps"
    request_macsec  = true
    encryption_mode = "no_encrypt"
  }

  assert {
    condition     = aws_dx_connection.this.request_macsec && aws_dx_connection.this.bandwidth == "400Gbps" && output.encryption_mode == "no_encrypt"
    error_message = "Supported MACsec bandwidth and explicit mode must be forwarded unchanged."
  }
}

run "imported_capable_request_false" {
  command = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    request_macsec  = false
    encryption_mode = "must_encrypt"
  }
  override_resource {
    target = aws_dx_connection.this
    values = {
      macsec_capable         = true
      port_encryption_status = "Encryption Up"
    }
  }
  assert {
    condition     = !aws_dx_connection.this.request_macsec && output.encryption_mode == "must_encrypt" && output.macsec_capable && output.port_encryption_status == "Encryption Up"
    error_message = "Imported capable circuits may enforce mode without changing the ForceNew request flag; status outputs retain exact reported values."
  }
}

run "all_meaningful_metadata_outputs" {
  providers = { aws = aws.reported }
  command   = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
  }

  assert {
    condition = (
      output.id == "dxcon-fguhmqlc" &&
      output.arn == "arn:aws:directconnect:us-east-1:123456789012:dxcon/dxcon-fguhmqlc" &&
      output.aws_device == "EqDC2-1a2b3c4d5e6f" &&
      output.has_logical_redundancy == "unknown" &&
      output.partner_name == "" &&
      output.port_encryption_status == "Unknown" &&
      output.encryption_mode == "no_encrypt" &&
      output.macsec_capable == false &&
      output.owner_account_id == "123456789012" &&
      output.jumbo_frame_capable == true &&
      output.name == "macsec-test" &&
      output.location == "EqDC2" &&
      output.bandwidth == "10Gbps" &&
      output.provider_name == "Example Partner" &&
      output.vlan_id == 100 &&
      jsonencode(output.tags_all) == "{}"
    )
    error_message = "All outputs must retain exact meaningful metadata, including service-reported mode and status."
  }
}

run "skip_destroy_override" {
  command = plan
  variables {
    connection_name = "macsec-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    skip_destroy    = false
  }

  assert {
    condition     = !aws_dx_connection.this.skip_destroy
    error_message = "The existing skip_destroy override must be preserved."
  }
}
