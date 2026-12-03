locals {
  subnets = {
    private-a = { zone = "ru-central1-a", cidr = "10.10.10.0/24", private = true }
    private-d = { zone = "ru-central1-d", cidr = "10.10.20.0/24", private = true }
    public-a  = { zone = "ru-central1-a", cidr = "10.10.30.0/24", private = false }
    public-d  = { zone = "ru-central1-d", cidr = "10.10.40.0/24", private = false }
  }
  security_groups = toset(["bastion", "web", "prometheus", "grafana", "elasticsearch", "kibana", "alb"])
  host_roles      = toset(["web", "prometheus", "grafana", "elasticsearch", "kibana"])
}

resource "yandex_vpc_network" "diploma" {
  name = "diploma-vpc"
}

resource "yandex_vpc_gateway" "nat" {
  name = "diploma-nat"
  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "private" {
  name       = "diploma-private-route"
  network_id = yandex_vpc_network.diploma.id
  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}

resource "yandex_vpc_subnet" "subnet" {
  for_each       = local.subnets
  name           = "diploma-${each.key}"
  zone           = each.value.zone
  network_id     = yandex_vpc_network.diploma.id
  v4_cidr_blocks = [each.value.cidr]
  route_table_id = each.value.private ? yandex_vpc_route_table.private.id : null
}

resource "yandex_vpc_security_group" "role" {
  for_each   = local.security_groups
  name       = "diploma-${each.key}-sg"
  network_id = yandex_vpc_network.diploma.id
}

resource "yandex_vpc_security_group_rule" "egress" {
  for_each               = local.security_groups
  security_group_binding = yandex_vpc_security_group.role[each.key].id
  direction              = "egress"
  protocol               = "ANY"
  v4_cidr_blocks         = ["0.0.0.0/0"]
  description            = "Outbound service traffic and package installation"
}

resource "yandex_vpc_security_group_rule" "ssh_bastion" {
  security_group_binding = yandex_vpc_security_group.role["bastion"].id
  direction              = "ingress"
  protocol               = "TCP"
  port                   = 22
  v4_cidr_blocks         = [var.admin_cidr]
  description            = "SSH from the control host"
}

resource "yandex_vpc_security_group_rule" "ssh_internal" {
  for_each               = local.host_roles
  security_group_binding = yandex_vpc_security_group.role[each.key].id
  direction              = "ingress"
  protocol               = "TCP"
  port                   = 22
  security_group_id      = yandex_vpc_security_group.role["bastion"].id
  description            = "SSH only from bastion"
}

locals {
  service_rules = {
    web_http     = { dst = "web", src = "alb", port = 80 }
    web_node     = { dst = "web", src = "prometheus", port = 9100 }
    web_nginx    = { dst = "web", src = "prometheus", port = 4040 }
    prom_grafana = { dst = "prometheus", src = "grafana", port = 9090 }
    es_web       = { dst = "elasticsearch", src = "web", port = 9200 }
    es_kibana    = { dst = "elasticsearch", src = "kibana", port = 9200 }
  }
  public_rules = {
    alb     = 80
    grafana = 3000
    kibana  = 5601
  }
}

resource "yandex_vpc_security_group_rule" "service" {
  for_each               = local.service_rules
  security_group_binding = yandex_vpc_security_group.role[each.value.dst].id
  direction              = "ingress"
  protocol               = "TCP"
  port                   = each.value.port
  security_group_id      = yandex_vpc_security_group.role[each.value.src].id
}

resource "yandex_vpc_security_group_rule" "public" {
  for_each               = local.public_rules
  security_group_binding = yandex_vpc_security_group.role[each.key].id
  direction              = "ingress"
  protocol               = "TCP"
  port                   = each.value
  v4_cidr_blocks         = ["0.0.0.0/0"]
}

resource "yandex_vpc_security_group_rule" "alb_healthchecks" {
  security_group_binding = yandex_vpc_security_group.role["alb"].id
  direction              = "ingress"
  protocol               = "TCP"
  port                   = 30080
  predefined_target      = "loadbalancer_healthchecks"
  description            = "Yandex load balancer health checks"
}
