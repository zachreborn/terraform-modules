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

run "rejects_log_group_class" {
  command = plan
  variables {
    log_group_class = "UNKNOWN"
  }
  expect_failures = [var.log_group_class]
}

run "rejects_log_group_retention_in_days" {
  command = plan
  variables {
    log_group_retention_in_days = 2
  }
  expect_failures = [var.log_group_retention_in_days]
}

run "rejects_endpoint_type" {
  command = plan
  variables {
    endpoint_type = "UNKNOWN"
  }
  expect_failures = [var.endpoint_type]
}

run "rejects_identity_provider_type" {
  command = plan
  variables {
    identity_provider_type = "UNKNOWN"
  }
  expect_failures = [var.identity_provider_type]
}

run "rejects_protocols" {
  command = plan
  variables {
    protocols = ["SFTP", "UNKNOWN"]
  }
  expect_failures = [var.protocols]
}

run "rejects_set_stat_option" {
  command = plan
  variables {
    set_stat_option = "UNKNOWN"
  }
  expect_failures = [var.set_stat_option]
}

run "rejects_storage_location" {
  command = plan
  variables {
    storage_location = "UNKNOWN"
  }
  expect_failures = [var.storage_location]
}

run "rejects_tls_session_resumption_mode" {
  command = plan
  variables {
    tls_session_resumption_mode = "UNKNOWN"
  }
  expect_failures = [var.tls_session_resumption_mode]
}
