# ssl_policy is Optional+Computed in the real provider. Non-TLS instance
# overrides below model only its service-reported null. OpenTofu rejects an
# override if the module incorrectly supplies any non-null configured value;
# mutation checks with ssl_policy = "wrong" fail for every non-TLS/mixed case.
mock_provider "aws" {
  mock_resource "aws_lb" {
    defaults = {
      id         = "lb-edge"
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/net/edge/0123456789abcdef"
      arn_suffix = "net/edge/0123456789abcdef"
      dns_name   = "edge.elb.amazonaws.com"
      zone_id    = "ZLBEDGE"
      vpc_id     = "vpc-0123456789abcdef0"
    }
  }
  mock_resource "aws_lb_listener" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/net/edge/0123456789abcdef/aaaaaaaaaaaaaaaa"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/edge/0123456789abcdef"
    }
  }
}
variables {
  name            = "edge"
  subnet_mappings = { a = { subnet_id = "subnet-0123456789abcdef0" } }
}

run "empty_listener_baseline" {
  command = plan
  variables {
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({}) && length(output.listeners) == 0 && length(output.target_groups) == 0 && length(output.listener_rules) == 0
    error_message = "Empty maps remain empty."
  }
  assert {
    condition     = output.id == "lb-edge" && output.name == "edge" && output.dns_name == "edge.elb.amazonaws.com" && output.zone_id == "ZLBEDGE" && output.vpc_id == "vpc-0123456789abcdef0" && output.arn_suffix == "net/edge/0123456789abcdef" && output.arn == aws_lb.load_balancer.arn
    error_message = "Existing LB metadata outputs remain exact."
  }
}

run "application_omitted" {
  command = plan
  variables {
    load_balancer_type = "application"
    listeners          = { "secure" = { "port" = 443, "protocol" = "HTTPS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111" } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "application_null" {
  command = plan
  variables {
    load_balancer_type = "application"
    listeners          = { "secure" = { "port" = 443, "protocol" = "HTTPS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = null } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "application_classical" {
  command = plan
  variables {
    load_balancer_type = "application"
    listeners          = { "secure" = { "port" = 443, "protocol" = "HTTPS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "application_fips" {
  command = plan
  variables {
    load_balancer_type = "application"
    listeners          = { "secure" = { "port" = 443, "protocol" = "HTTPS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09" } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "http_no_tls_policy" {
  # ssl_policy is Optional+Computed; model the service null only for non-TLS resources.
  override_resource {
    target = aws_lb_listener.listener["plain"]
    values = { ssl_policy = null }
  }
  command = plan
  variables {
    load_balancer_type = "application"
    listeners          = { "plain" = { "port" = 80, "protocol" = "HTTP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" } } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "plain" = tostring(null) })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["plain"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "http_rejects_explicit_policy" {
  command = plan
  variables {
    load_balancer_type = "application"
    listeners          = { "plain" = { "port" = 80, "protocol" = "HTTP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" } }
  }
  expect_failures = [aws_lb_listener.listener]
}

run "network_omitted" {
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "secure" = { "port" = 443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111" } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "network_null" {
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "secure" = { "port" = 443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = null } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "network_classical" {
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "secure" = { "port" = 443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "network_fips" {
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "secure" = { "port" = 443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09" } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "secure" = "ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09" })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["secure"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "tcp_no_tls_policy" {
  # ssl_policy is Optional+Computed; model the service null only for non-TLS resources.
  override_resource {
    target = aws_lb_listener.listener["plain"]
    values = { ssl_policy = null }
  }
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "plain" = { "port" = 80, "protocol" = "TCP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" } } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "plain" = tostring(null) })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["plain"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "tcp_rejects_explicit_policy" {
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "plain" = { "port" = 80, "protocol" = "TCP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" } }
  }
  expect_failures = [aws_lb_listener.listener]
}

run "udp_no_tls_policy" {
  # ssl_policy is Optional+Computed; model the service null only for non-TLS resources.
  override_resource {
    target = aws_lb_listener.listener["plain"]
    values = { ssl_policy = null }
  }
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "plain" = { "port" = 53, "protocol" = "UDP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" } } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "plain" = tostring(null) })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["plain"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "udp_rejects_explicit_policy" {
  command = plan
  variables {
    load_balancer_type = "network"
    listeners          = { "plain" = { "port" = 53, "protocol" = "UDP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" } }
  }
  expect_failures = [aws_lb_listener.listener]
}

run "gateway_geneve_no_policy" {
  # ssl_policy is Optional+Computed; model the service null only for non-TLS resources.
  override_resource {
    target = aws_lb_listener.listener["gateway"]
    values = { ssl_policy = null }
  }
  command = plan
  variables {
    load_balancer_type = "gateway"
    # GENEVE/6081 is a target-group setting. AWS requires gateway listener
    # port/protocol to be omitted, represented by null in the existing object.
    listeners = { gateway = { port = null, protocol = null, default_action = { type = "forward", target_group_key = "geneve" } } }
    target_groups = {
      geneve = {
        name         = "edge-geneve"
        port         = 6081
        protocol     = "GENEVE"
        target_type  = "ip"
        vpc_id       = "vpc-0123456789abcdef0"
        health_check = {}
        stickiness   = []
      }
    }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "gateway" = tostring(null) })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["gateway"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = output.listeners["gateway"].default_action[0].target_group_arn == output.target_groups["geneve"].arn && output.target_groups["geneve"].protocol == "GENEVE" && output.target_groups["geneve"].port == 6081
    error_message = "Gateway forwarding must retain its actual GENEVE target and port."
  }
}

run "geneve_rejects_explicit_policy" {
  command = plan
  variables {
    load_balancer_type = "gateway"
    listeners          = { "gateway" = { "port" = null, "protocol" = null, "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" } }
  }
  expect_failures = [aws_lb_listener.listener]
}

run "mixed_listener_map_retains_exact_values" {
  # ssl_policy is Optional+Computed; model the service null only for non-TLS resources.
  override_resource {
    target = aws_lb_listener.listener["tcp"]
    values = { ssl_policy = null }
  }
  # ssl_policy is Optional+Computed; model the service null only for non-TLS resources.
  override_resource {
    target = aws_lb_listener.listener["udp"]
    values = { ssl_policy = null }
  }
  command = plan
  variables {
    listeners = { "tls_default" = { "port" = 443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111" }, "tls_null" = { "port" = 8443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = null }, "tls_fips" = { "port" = 9443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09" }, "tls_old" = { "port" = 10443, "protocol" = "TLS", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" }, "certificate_arn" = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-1111-1111-1111-111111111111", "ssl_policy" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" }, "tcp" = { "port" = 80, "protocol" = "TCP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" } }, "udp" = { "port" = 53, "protocol" = "UDP", "default_action" = { "type" = "forward", "target_group_arn" = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef" } } }
  }
  assert {
    condition     = output.listener_ssl_policies == tomap({ "tls_default" = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09", "tls_null" = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09", "tls_fips" = "ELBSecurityPolicy-TLS13-1-2-Res-FIPS-PQ-2025-09", "tls_old" = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06", "tcp" = null, "udp" = null })
    error_message = "Complete policy map must retain exact keys and contextual values."
  }
  assert {
    condition     = alltrue([for key, policy in output.listener_ssl_policies : aws_lb_listener.listener[key].ssl_policy == policy])
    error_message = "Each actual listener must use its effective policy."
  }
  assert {
    condition     = keys(output.listeners) == ["tcp", "tls_default", "tls_fips", "tls_null", "tls_old", "udp"]
    error_message = "Existing full listener output must retain all keys."
  }
  assert {
    condition     = alltrue([for key, listener in aws_lb_listener.listener : listener.default_action[0].target_group_arn == "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/external/0123456789abcdef"])
    error_message = "Listener forwarding must be unchanged."
  }
}

run "invalid_load_balancer_type" {
  command = plan
  variables {
    load_balancer_type = "classic"
  }
  expect_failures = [var.load_balancer_type]
}
