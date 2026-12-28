mock_provider "aws" {}

variables {
  enable_identity_center_scp    = false
  enable_leave_organization_scp = false
  enable_root_access_key_scp    = false
}

run "accepts_printable_path_punctuation" {
  command = plan
  variables {
    enable_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    network_access_scp_exempted_role_arns = [
      "arn:aws:iam::123456789012:role/team!security/Recovery",
      "arn:aws:iam::123456789012:role/[blue]:ops$/nested{path}/Recovery",
    ]
  }
  assert {
    condition     = tolist(jsondecode(output.network_access_scp_content).Statement[0].Condition.ArnNotEqualsIfExists["aws:PrincipalArn"]) == sort(var.network_access_scp_exempted_role_arns)
    error_message = "Valid printable path punctuation must be preserved in exact role exceptions."
  }
}

run "accepts_maximum_path_and_role_name_lengths" {
  command = plan
  variables {
    enable_network_access_scp           = true
    network_access_scp_allowed_vpce_ids = ["vpce-0123456789abcdef0"]
    network_access_scp_exempted_role_arns = [
      format("arn:aws:iam::123456789012:role/%s/%s", join("", [for i in range(510) : "a"]), join("", [for i in range(64) : "r"])),
    ]
  }
  assert {
    condition     = jsondecode(output.network_access_scp_content).Statement[0].Condition.ArnNotEqualsIfExists["aws:PrincipalArn"] == var.network_access_scp_exempted_role_arns
    error_message = "A 512-character path and 64-character role name must be accepted without truncation."
  }
}

run "rejects_path_over_512_characters" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = [
      format("arn:aws:iam::123456789012:role/%s/Recovery", join("", [for i in range(511) : "a"])),
    ]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_role_name_over_64_characters" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = [
      format("arn:aws:iam::123456789012:role/team/%s", join("", [for i in range(65) : "r"])),
    ]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_wildcard_in_path" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/team*/Recovery"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_question_mark_in_path" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/team?/Recovery"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_policy_variable_in_path" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/$${aws:PrincipalTag/team}/Recovery"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_space_in_path" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/team security/Recovery"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}

run "rejects_non_ascii_path" {
  command = plan
  variables {
    network_access_scp_exempted_role_arns = ["arn:aws:iam::123456789012:role/\u00e9quipe/Recovery"]
  }
  expect_failures = [var.network_access_scp_exempted_role_arns]
}
