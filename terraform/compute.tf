data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2204-lts"
  folder_id = "standard-images"
}

locals {
  machines = {
    web-1         = { role = "web", subnet = "private-a", ip = "10.10.10.11", ram = 2, disk = 10, public = false }
    web-2         = { role = "web", subnet = "private-d", ip = "10.10.20.11", ram = 2, disk = 10, public = false }
    prometheus    = { role = "prometheus", subnet = "private-a", ip = "10.10.10.12", ram = 2, disk = 10, public = false }
    grafana       = { role = "grafana", subnet = "public-a", ip = "10.10.30.12", ram = 2, disk = 10, public = true }
    elasticsearch = { role = "elasticsearch", subnet = "private-d", ip = "10.10.20.12", ram = 4, disk = 30, public = false }
    kibana        = { role = "kibana", subnet = "public-d", ip = "10.10.40.12", ram = 4, disk = 20, public = true }
    bastion       = { role = "bastion", subnet = "public-a", ip = "10.10.30.11", ram = 2, disk = 10, public = true }
  }
}

resource "yandex_compute_instance" "vm" {
  for_each                  = local.machines
  name                      = each.key
  hostname                  = each.key
  platform_id               = "standard-v3"
  zone                      = local.subnets[each.value.subnet].zone
  allow_stopping_for_update = true

  resources {
    cores         = 2
    memory        = each.value.ram
    core_fraction = 20
  }

  scheduling_policy {
    preemptible = var.preemptible
  }

  boot_disk {
    auto_delete = true
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      size     = each.value.disk
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.subnet[each.value.subnet].id
    ip_address         = each.value.ip
    nat                = each.value.public
    security_group_ids = [yandex_vpc_security_group.role[each.value.role].id]
  }

  metadata = {
    ssh-keys = "ubuntu:${trimspace(file(pathexpand(var.ssh_public_key_path)))}"
  }

  labels = { project = "netology-diplom" }

  depends_on = [
    yandex_vpc_security_group_rule.egress,
    yandex_vpc_security_group_rule.ssh_bastion,
    yandex_vpc_security_group_rule.ssh_internal,
    yandex_vpc_security_group_rule.service,
    yandex_vpc_security_group_rule.public
  ]
}
