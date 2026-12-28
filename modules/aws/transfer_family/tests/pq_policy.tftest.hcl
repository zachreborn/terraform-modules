mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012", arn = "arn:aws:iam::123456789012:root", user_id = "test" }
  }
  mock_data "aws_region" {
    defaults = { name = "us-east-1", region = "us-east-1" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:123456789012:key/11111111-1111-1111-1111-111111111111", key_id = "11111111-1111-1111-1111-111111111111" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/transfer-edge", name = "transfer-edge" }
  }
  mock_resource "aws_iam_policy" {
    defaults = { arn = "arn:aws:iam::123456789012:policy/transfer-edge" }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:us-east-1:123456789012:log-group:/aws/transfer/edge" }
  }
  mock_resource "aws_s3_bucket" {
    defaults = { id = "transfer-edge-bucket", bucket = "transfer-edge-bucket", arn = "arn:aws:s3:::transfer-edge-bucket" }
  }
  mock_resource "aws_transfer_server" {
    defaults = {
      id                   = "s-0123456789abcdef0"
      arn                  = "arn:aws:transfer:us-east-1:123456789012:server/s-0123456789abcdef0"
      endpoint             = "s-0123456789abcdef0.server.transfer.us-east-1.amazonaws.com"
      host_key_fingerprint = "test-host-fingerprint"
    }
  }
}
# Override only computed attributes on real nested resources, never child modules.
override_resource {
  target = module.transfer_family_logging_iam_role.aws_iam_role.this
  values = { arn = "arn:aws:iam::123456789012:role/transfer-logging", name = "transfer-logging" }
}
override_resource {
  target = module.transfer_family_iam_role.aws_iam_role.this
  values = { arn = "arn:aws:iam::123456789012:role/transfer-users", name = "transfer-users" }
}
override_resource {
  target = module.transfer_family_logging_iam_role_policy.aws_iam_policy.this
  values = { arn = "arn:aws:iam::123456789012:policy/transfer-logging" }
}
override_resource {
  target = module.transfer_family_iam_role_policy.aws_iam_policy.this
  values = { arn = "arn:aws:iam::123456789012:policy/transfer-users" }
}
variables { name = "edge" }

run "sftp_baseline" {
  command = plan
  variables {
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2025-03" && output.security_policy_name == "TransferSecurityPolicy-2025-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
  assert {
    condition     = length(aws_transfer_user.this) == 0 && length(aws_transfer_ssh_key.this) == 0 && length(aws_transfer_server.this.endpoint_details) == 0
    error_message = "PUBLIC baseline has no users or VPC details."
  }
  assert {
    condition     = var.as2_transports == null
    error_message = "Null AS2 transport remains accepted."
  }
  assert {
    condition     = output.server_id == "s-0123456789abcdef0" && output.server_arn == "arn:aws:transfer:us-east-1:123456789012:server/s-0123456789abcdef0" && output.server_endpoint == "s-0123456789abcdef0.server.transfer.us-east-1.amazonaws.com" && output.server_host_key_fingerprint == "test-host-fingerprint"
    error_message = "Existing server metadata outputs remain exact."
  }
}

run "policy_fips_2025_03" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-FIPS-2025-03"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-FIPS-2025-03" && output.security_policy_name == "TransferSecurityPolicy-FIPS-2025-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_2024_01" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-2024-01"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2024-01" && output.security_policy_name == "TransferSecurityPolicy-2024-01"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_2018_11" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-2018-11"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2018-11" && output.security_policy_name == "TransferSecurityPolicy-2018-11"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_2020_06" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-2020-06"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2020-06" && output.security_policy_name == "TransferSecurityPolicy-2020-06"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_fips_2020_06" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-FIPS-2020-06"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-FIPS-2020-06" && output.security_policy_name == "TransferSecurityPolicy-FIPS-2020-06"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_fips_2023_05" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-FIPS-2023-05"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-FIPS-2023-05" && output.security_policy_name == "TransferSecurityPolicy-FIPS-2023-05"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_2022_03" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-2022-03"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2022-03" && output.security_policy_name == "TransferSecurityPolicy-2022-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_2023_05" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-2023-05"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2023-05" && output.security_policy_name == "TransferSecurityPolicy-2023-05"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_pq_ssh_experimental_2023_04" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-PQ-SSH-Experimental-2023-04"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-PQ-SSH-Experimental-2023-04" && output.security_policy_name == "TransferSecurityPolicy-PQ-SSH-Experimental-2023-04"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "policy_pq_ssh_fips_experimental_2023_04" {
  command = plan
  variables {
    security_policy_name = "TransferSecurityPolicy-PQ-SSH-FIPS-Experimental-2023-04"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-PQ-SSH-FIPS-Experimental-2023-04" && output.security_policy_name == "TransferSecurityPolicy-PQ-SSH-FIPS-Experimental-2023-04"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP"]) && output.protocols == toset(["SFTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
}

run "rejects_unknown_policy" {
  command = plan
  variables {
    security_policy_name = "unknown"
  }
  expect_failures = [var.security_policy_name]
}

run "rejects_empty_policy" {
  command = plan
  variables {
    security_policy_name = ""
  }
  expect_failures = [var.security_policy_name]
}

run "rejects_null_policy" {
  command = plan
  variables {
    security_policy_name = null
  }
  expect_failures = [var.security_policy_name]
}

run "rejects_whitespace_policy" {
  command = plan
  variables {
    security_policy_name = " "
  }
  expect_failures = [var.security_policy_name]
}
