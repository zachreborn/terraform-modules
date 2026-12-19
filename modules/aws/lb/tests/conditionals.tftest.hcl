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

run "application_target_health_and_stickiness" {
  command = plan
  variables {
    load_balancer_type         = "application"
    internal                   = true
    enable_deletion_protection = true
    security_groups            = ["sg-0123456789abcdef0"]
    target_groups = {
      app = {
        name                          = "edge-app"
        port                          = 8080
        protocol                      = "HTTP"
        target_type                   = "ip"
        vpc_id                        = "vpc-0123456789abcdef0"
        slow_start                    = 30
        load_balancing_algorithm_type = "least_outstanding_requests"
        health_check                  = { check = { protocol = "HTTP", path = "/health", matcher = "200", healthy_threshold = 2, unhealthy_threshold = 4 } }
        stickiness                    = [{ type = "lb_cookie", cookie_duration = 60 }]
        tags                          = { Team = "edge" }
      }
    }
  }
  assert {
    condition     = output.target_groups["app"].port == 8080 && output.target_groups["app"].protocol == "HTTP" && output.target_groups["app"].slow_start == 30 && output.target_groups["app"].load_balancing_algorithm_type == "least_outstanding_requests"
    error_message = "Application target output preserves exact target configuration."
  }
  assert {
    condition     = output.target_groups["app"].health_check[0].path == "/health" && output.target_groups["app"].health_check[0].matcher == "200" && output.target_groups["app"].health_check[0].healthy_threshold == 2 && output.target_groups["app"].health_check[0].unhealthy_threshold == 4 && output.target_groups["app"].stickiness[0].type == "lb_cookie" && output.target_groups["app"].stickiness[0].cookie_duration == 60 && output.target_groups["app"].tags["Team"] == "edge"
    error_message = "Configured health-check and stickiness blocks retain exact values."
  }
  assert {
    condition     = aws_lb.load_balancer.internal && aws_lb.load_balancer.enable_deletion_protection && aws_lb.load_balancer.enable_http2 && aws_lb.load_balancer.security_groups == toset(["sg-0123456789abcdef0"]) && aws_lb.load_balancer.idle_timeout == 60
    error_message = "Application-only settings and caller protection overrides are preserved."
  }
}
run "network_target_options" {
  command = plan
  variables {
    load_balancer_type                                           = "network"
    enable_cross_zone_load_balancing                             = true
    dns_record_client_routing_policy                             = "availability_zone_affinity"
    enforce_security_group_inbound_rules_on_private_link_traffic = "off"
    target_groups = {
      tcp = {
        name                            = "edge-tcp"
        port                            = 8080
        protocol                        = "TCP"
        target_type                     = "ip"
        vpc_id                          = "vpc-0123456789abcdef0"
        target_group_proxy_protocol_v2  = true
        target_group_preserve_client_ip = true
        health_check                    = {}
        stickiness                      = []
      }
    }
  }
  assert {
    condition     = output.target_groups["tcp"].proxy_protocol_v2 && output.target_groups["tcp"].preserve_client_ip && output.target_groups["tcp"].protocol == "TCP" && length(output.target_groups["tcp"].stickiness) == 0
    error_message = "Network-only target options remain configured independently of listener policies."
  }
  assert {
    condition     = aws_lb.load_balancer.enable_cross_zone_load_balancing && aws_lb.load_balancer.dns_record_client_routing_policy == "availability_zone_affinity" && aws_lb.load_balancer.enforce_security_group_inbound_rules_on_private_link_traffic == "off"
    error_message = "Network-only load balancer inputs retain their exact configured values."
  }
}
