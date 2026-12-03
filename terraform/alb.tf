resource "yandex_alb_target_group" "web" {
  name = "diploma-web-targets"

  dynamic "target" {
    for_each = { for k, v in local.machines : k => v if v.role == "web" }
    content {
      subnet_id  = yandex_vpc_subnet.subnet[target.value.subnet].id
      ip_address = yandex_compute_instance.vm[target.key].network_interface[0].ip_address
    }
  }
}

resource "yandex_alb_backend_group" "web" {
  name = "diploma-web-backends"

  http_backend {
    name             = "nginx"
    weight           = 1
    port             = 80
    target_group_ids = [yandex_alb_target_group.web.id]

    load_balancing_config {
      mode            = "ROUND_ROBIN"
      panic_threshold = 0
    }

    healthcheck {
      interval            = "5s"
      timeout             = "2s"
      healthcheck_port     = 80
      healthy_threshold   = 2
      unhealthy_threshold = 2

      http_healthcheck {
        path = "/"
      }
    }
  }
}

resource "yandex_alb_http_router" "web" {
  name = "diploma-http-router"
}

resource "yandex_alb_virtual_host" "web" {
  name           = "diploma-vhost"
  http_router_id = yandex_alb_http_router.web.id

  route {
    name = "root"
    http_route {
      http_match {
        path {
          prefix = "/"
        }
      }
      http_route_action {
        backend_group_id = yandex_alb_backend_group.web.id
        timeout          = "10s"
      }
    }
  }
}

resource "yandex_alb_load_balancer" "site" {
  count              = var.create_alb ? 1 : 0
  name               = "diploma-alb"
  network_id         = yandex_vpc_network.diploma.id
  security_group_ids = [yandex_vpc_security_group.role["alb"].id]

  allocation_policy {
    location {
      zone_id   = "ru-central1-a"
      subnet_id = yandex_vpc_subnet.subnet["public-a"].id
    }
    location {
      zone_id   = "ru-central1-d"
      subnet_id = yandex_vpc_subnet.subnet["public-d"].id
    }
  }

  auto_scale_policy {
    min_zone_size = 2
    max_size      = 4
  }

  listener {
    name = "http"
    endpoint {
      address {
        external_ipv4_address {}
      }
      ports = [80]
    }
    http {
      handler {
        http_router_id = yandex_alb_http_router.web.id
      }
    }
  }

  log_options {
    disable = true
  }

  depends_on = [yandex_vpc_security_group_rule.alb_healthchecks, yandex_vpc_security_group_rule.public,
    yandex_vpc_security_group_rule.egress, yandex_vpc_security_group_rule.service,
    yandex_alb_virtual_host.web]
}
