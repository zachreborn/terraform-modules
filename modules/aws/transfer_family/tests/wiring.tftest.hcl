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

run "multiple_users_real_child_wiring" {
  command = plan
  assert {
    condition     = module.kms_key.enable_key_rotation == true && module.kms_key.multi_region == false && module.kms_key.deletion_window_in_days == 30 && module.kms_key.description == var.key_description && module.kms_key.alias_name_prefix == var.key_name_prefix
    error_message = "Real child KMS rotation, regional scope, deletion window and alias choices stay unchanged."
  }
  variables {
    users           = { "logical" = { "username" = "alice", "public_key" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE1vY2tQdWJsaWNLZXlOb1ByaXZhdGVNYXRlcmlhbA==", "tags" = { "Team" = "partners" } }, "root" = { "username" = "bob", "home_directory_type" = "PATH", "public_key" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE1vY2tQdWJsaWNLZXlOb1ByaXZhdGVNYXRlcmlhbA==" }, "path" = { "username" = "carol", "home_directory_type" = "PATH", "home_directory" = "incoming", "policy" = "{\"Version\":\"2012-10-17\",\"Statement\":[]}", "public_key" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE1vY2tQdWJsaWNLZXlOb1ByaXZhdGVNYXRlcmlhbA==" } }
    set_stat_option = "ENABLE_NO_OP"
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
    condition     = aws_transfer_server.this.logging_role == "arn:aws:iam::123456789012:role/transfer-logging" && output.logging_role_arn == aws_transfer_server.this.logging_role
    error_message = "Logging role comes from real IAM child computed ARN."
  }
  assert {
    condition     = aws_transfer_server.this.structured_log_destinations == toset(["arn:aws:logs:us-east-1:123456789012:log-group:/aws/transfer/edge:*"]) && output.cloudwatch_log_group_arn == "arn:aws:logs:us-east-1:123456789012:log-group:/aws/transfer/edge" && output.cloudwatch_log_group_name == "/aws/transfer/edge"
    error_message = "Log destination comes from real CloudWatch child output."
  }
  assert {
    condition     = output.s3_bucket_arn == "arn:aws:s3:::transfer-edge-bucket"
    error_message = "Bucket ARN remains the real child output."
  }
  assert {
    condition     = keys(aws_transfer_user.this) == ["logical", "path", "root"] && keys(aws_transfer_ssh_key.this) == ["logical", "path", "root"]
    error_message = "Users and authentication key identities are preserved."
  }
  assert {
    condition     = aws_transfer_user.this["logical"].home_directory == null && aws_transfer_user.this["logical"].policy == null && aws_transfer_user.this["logical"].home_directory_mappings[0].entry == "/" && aws_transfer_user.this["logical"].home_directory_mappings[0].target == "/transfer-edge-bucket/alice"
    error_message = "Logical home maps the actual child bucket and username."
  }
  assert {
    condition     = aws_transfer_user.this["root"].home_directory == "/transfer-edge-bucket" && length(aws_transfer_user.this["root"].home_directory_mappings) == 0 && jsondecode(aws_transfer_user.this["root"].policy).Statement[0].Resource == ["arn:aws:s3:::$${Transfer:HomeBucket}"]
    error_message = "PATH root retains default session policy and no logical mappings."
  }
  assert {
    condition     = aws_transfer_user.this["path"].home_directory == "/transfer-edge-bucket/incoming" && aws_transfer_user.this["path"].policy == var.users["path"].policy
    error_message = "PATH suffix and explicit policy are preserved."
  }
  assert {
    condition     = alltrue([for key, user in aws_transfer_user.this : user.role == "arn:aws:iam::123456789012:role/transfer-users" && user.server_id == "s-0123456789abcdef0" && user.user_name == var.users[key].username])
    error_message = "User role and server references use real child/resource outputs."
  }
  assert {
    condition     = alltrue([for key, ssh_key in aws_transfer_ssh_key.this : ssh_key.server_id == "s-0123456789abcdef0" && ssh_key.user_name == var.users[key].username && ssh_key.body == var.users[key].public_key])
    error_message = "SSH key bodies and per-user wiring remain unchanged."
  }
  assert {
    condition     = aws_transfer_user.this["logical"].tags["Team"] == "partners" && aws_transfer_user.this["logical"].tags["terraform"] == "true"
    error_message = "User and parent tags still merge."
  }
}
