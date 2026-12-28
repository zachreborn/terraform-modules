mock_provider "aws" {}

run "rejects_macsec_at_1gbps" {
  command = plan
  variables {
    connection_name = "validation-test"
    location        = "EqDC2"
    bandwidth       = "1Gbps"
    request_macsec  = true
  }
  expect_failures = [aws_dx_connection.this]
}

run "rejects_macsec_at_hosted_speed" {
  command = plan
  variables {
    connection_name = "validation-test"
    location        = "EqDC2"
    bandwidth       = "500Mbps"
    request_macsec  = true
  }
  expect_failures = [aws_dx_connection.this]
}

run "rejects_empty_encryption_mode" {
  command = plan
  variables {
    connection_name = "validation-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    encryption_mode = ""
  }
  expect_failures = [var.encryption_mode]
}

run "rejects_whitespace_encryption_mode" {
  command = plan
  variables {
    connection_name = "validation-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    encryption_mode = " "
  }
  expect_failures = [var.encryption_mode]
}

run "rejects_invalid_encryption_mode" {
  command = plan
  variables {
    connection_name = "validation-test"
    location        = "EqDC2"
    bandwidth       = "10Gbps"
    encryption_mode = "always_encrypt"
  }
  expect_failures = [var.encryption_mode]
}
