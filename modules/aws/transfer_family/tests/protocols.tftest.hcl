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

run "mixed_sftp_ftps_valid_prerequisites" {
  command = plan
  variables {
    protocols              = ["SFTP", "FTPS"]
    identity_provider_type = "API_GATEWAY"
    url                    = "https://example.execute-api.us-east-1.amazonaws.com/prod"
    invocation_role        = "arn:aws:iam::123456789012:role/transfer-auth"
    users                  = {}
    endpoint_type          = "VPC"
    vpc_id                 = "vpc-0123456789abcdef0"
    subnet_ids             = ["subnet-0123456789abcdef0"]
    security_group_ids     = ["sg-0123456789abcdef0"]
    certificate            = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2025-03" && output.security_policy_name == "TransferSecurityPolicy-2025-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["SFTP", "FTPS"]) && output.protocols == toset(["SFTP", "FTPS"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
  assert {
    condition     = aws_transfer_server.this.identity_provider_type == "API_GATEWAY" && aws_transfer_server.this.url == var.url && aws_transfer_server.this.invocation_role == var.invocation_role
    error_message = "Non-SFTP authentication prerequisites must be wired."
  }
  assert {
    condition     = length(aws_transfer_server.this.endpoint_details) == 1 && aws_transfer_server.this.endpoint_details[0].vpc_id == var.vpc_id && aws_transfer_server.this.endpoint_details[0].subnet_ids == toset(var.subnet_ids) && aws_transfer_server.this.endpoint_details[0].security_group_ids == toset(var.security_group_ids) && length(aws_transfer_server.this.endpoint_details[0].address_allocation_ids) == 0
    error_message = "VPC wiring is exact and FTP has no public address allocations."
  }
  assert {
    condition     = aws_transfer_server.this.certificate == var.certificate
    error_message = "FTPS certificate reaches server."
  }
}

run "ftps_valid_prerequisites" {
  command = plan
  variables {
    protocols                        = ["FTPS"]
    identity_provider_type           = "API_GATEWAY"
    url                              = "https://example.execute-api.us-east-1.amazonaws.com/prod"
    invocation_role                  = "arn:aws:iam::123456789012:role/transfer-auth"
    users                            = {}
    endpoint_type                    = "VPC"
    vpc_id                           = "vpc-0123456789abcdef0"
    subnet_ids                       = ["subnet-0123456789abcdef0"]
    security_group_ids               = ["sg-0123456789abcdef0"]
    certificate                      = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111"
    passive_ip                       = "10.0.1.10"
    tls_session_resumption_mode      = "ENFORCED"
    pre_authentication_login_banner  = "Authorized users only"
    post_authentication_login_banner = "Welcome"
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2025-03" && output.security_policy_name == "TransferSecurityPolicy-2025-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["FTPS"]) && output.protocols == toset(["FTPS"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
  assert {
    condition     = aws_transfer_server.this.identity_provider_type == "API_GATEWAY" && aws_transfer_server.this.url == var.url && aws_transfer_server.this.invocation_role == var.invocation_role
    error_message = "Non-SFTP authentication prerequisites must be wired."
  }
  assert {
    condition     = length(aws_transfer_server.this.endpoint_details) == 1 && aws_transfer_server.this.endpoint_details[0].vpc_id == var.vpc_id && aws_transfer_server.this.endpoint_details[0].subnet_ids == toset(var.subnet_ids) && aws_transfer_server.this.endpoint_details[0].security_group_ids == toset(var.security_group_ids) && length(aws_transfer_server.this.endpoint_details[0].address_allocation_ids) == 0
    error_message = "VPC wiring is exact and FTP has no public address allocations."
  }
  assert {
    condition     = aws_transfer_server.this.certificate == var.certificate
    error_message = "FTPS certificate reaches server."
  }
  assert {
    condition     = aws_transfer_server.this.protocol_details[0].passive_ip == "10.0.1.10" && aws_transfer_server.this.protocol_details[0].tls_session_resumption_mode == "ENFORCED" && aws_transfer_server.this.pre_authentication_login_banner == "Authorized users only" && aws_transfer_server.this.post_authentication_login_banner == "Welcome"
    error_message = "Optional FTPS details and banners are preserved."
  }
}

run "ftp_valid_prerequisites" {
  command = plan
  variables {
    protocols              = ["FTP"]
    identity_provider_type = "API_GATEWAY"
    url                    = "https://example.execute-api.us-east-1.amazonaws.com/prod"
    invocation_role        = "arn:aws:iam::123456789012:role/transfer-auth"
    users                  = {}
    endpoint_type          = "VPC"
    vpc_id                 = "vpc-0123456789abcdef0"
    subnet_ids             = ["subnet-0123456789abcdef0"]
    security_group_ids     = ["sg-0123456789abcdef0"]
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2025-03" && output.security_policy_name == "TransferSecurityPolicy-2025-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["FTP"]) && output.protocols == toset(["FTP"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
  assert {
    condition     = aws_transfer_server.this.identity_provider_type == "API_GATEWAY" && aws_transfer_server.this.url == var.url && aws_transfer_server.this.invocation_role == var.invocation_role
    error_message = "Non-SFTP authentication prerequisites must be wired."
  }
  assert {
    condition     = length(aws_transfer_server.this.endpoint_details) == 1 && aws_transfer_server.this.endpoint_details[0].vpc_id == var.vpc_id && aws_transfer_server.this.endpoint_details[0].subnet_ids == toset(var.subnet_ids) && aws_transfer_server.this.endpoint_details[0].security_group_ids == toset(var.security_group_ids) && length(aws_transfer_server.this.endpoint_details[0].address_allocation_ids) == 0
    error_message = "VPC wiring is exact and FTP has no public address allocations."
  }
  assert {
    condition     = aws_transfer_server.this.certificate == var.certificate
    error_message = "FTPS certificate reaches server."
  }
}

run "as2_vpc_s3_http" {
  command = plan
  variables {
    protocols      = ["AS2"]
    endpoint_type  = "VPC"
    vpc_id         = "vpc-0123456789abcdef0"
    subnet_ids     = ["subnet-0123456789abcdef0"]
    as2_transports = ["HTTP"]
    users          = {}
  }
  assert {
    condition     = aws_transfer_server.this.security_policy_name == "TransferSecurityPolicy-2025-03" && output.security_policy_name == "TransferSecurityPolicy-2025-03"
    error_message = "Actual server and policy output must use exact selected configuration."
  }
  assert {
    condition     = aws_transfer_server.this.protocols == toset(["AS2"]) && output.protocols == toset(["AS2"])
    error_message = "Protocols are an exact set, not a claim of non-SFTP hybrid support."
  }
  assert {
    condition     = aws_transfer_server.this.domain == "S3" && aws_transfer_server.this.protocol_details[0].as2_transports == toset(["HTTP"])
    error_message = "AS2 uses VPC/S3 with one HTTP transport."
  }
}

run "explicit_null_transport" {
  command = plan
  variables {
    as2_transports = null
  }
  assert {
    condition     = var.as2_transports == null
    error_message = "Explicit null transport is allowed."
  }
}

run "rejects_empty_transport" {
  command = plan
  variables {
    as2_transports = []
  }
  expect_failures = [var.as2_transports]
}

run "rejects_duplicate_transport" {
  command = plan
  variables {
    as2_transports = ["HTTP", "HTTP"]
  }
  expect_failures = [var.as2_transports]
}

run "rejects_invalid_transport" {
  command = plan
  variables {
    as2_transports = ["HTTPS"]
  }
  expect_failures = [var.as2_transports]
}

run "rejects_null_member_transport" {
  command = plan
  variables {
    as2_transports = [null]
  }
  expect_failures = [var.as2_transports]
}
