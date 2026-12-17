mock_provider "aws" {
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/main/0123456789abcdef"
    }
  }

  mock_resource "aws_lb" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/net/example/0123456789abcdef"
    }
  }
}

variables {
  name = "listener-weight-test"
  subnet_mappings = {
    a = {
      subnet_id = "subnet-0123456789abcdef0"
    }
  }
}

run "forwarding_weights_are_configurable_per_listener" {
  command = plan

  variables {
    listeners = {
      for key, weight in {
        omitted = null
        zero    = 0
        one     = 1
        custom  = 100
        maximum = 999
        } : key => {
        port     = 80 + index(["omitted", "zero", "one", "custom", "maximum"], key)
        protocol = "TCP"
        default_action = {
          type             = "forward"
          target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"
          weight           = weight
        }
      }
    }
  }

  assert {
    condition = alltrue([
      for key, expected in {
        omitted = 0
        zero    = 0
        one     = 1
        custom  = 100
        maximum = 999
      } : one(aws_lb_listener.listener[key].default_action[0].forward[0].target_group).weight == expected
    ])
    error_message = "Each listener must pass its own configured weight to the forwarding target group, with null defaulting to 0."
  }
}

run "omitted_weight_defaults_to_zero_for_managed_target_group" {
  command = plan

  variables {
    target_groups = {
      main = {
        name         = "main-tg"
        port         = 80
        protocol     = "TCP"
        target_type  = "ip"
        vpc_id       = "vpc-0123456789abcdef0"
        health_check = {}
        stickiness   = []
      }
    }
    listeners = {
      tcp = {
        port     = 80
        protocol = "TCP"
        default_action = {
          type = "forward"
        }
      }
    }
  }

  assert {
    condition     = one(aws_lb_listener.listener["tcp"].default_action[0].forward[0].target_group).weight == 0
    error_message = "Omitting weight must preserve the existing default of 0."
  }
}

run "reject_negative_weight" {
  command = plan

  variables {
    listeners = {
      tcp = {
        port     = 80
        protocol = "TCP"
        default_action = {
          type             = "forward"
          target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"
          weight           = -1
        }
      }
    }
  }

  expect_failures = [var.listeners]
}

run "reject_weight_above_maximum" {
  command = plan

  variables {
    listeners = {
      tcp = {
        port     = 80
        protocol = "TCP"
        default_action = {
          type             = "forward"
          target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"
          weight           = 1000
        }
      }
    }
  }

  expect_failures = [var.listeners]
}

run "reject_fractional_weight" {
  command = plan

  variables {
    listeners = {
      tcp = {
        port     = 80
        protocol = "TCP"
        default_action = {
          type             = "forward"
          target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"
          weight           = 0.5
        }
      }
    }
  }

  expect_failures = [var.listeners]
}
