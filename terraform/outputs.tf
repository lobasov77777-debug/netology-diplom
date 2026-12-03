output "machines" {
  value = { for name, vm in yandex_compute_instance.vm : name => {
    role       = local.machines[name].role
    private_ip = vm.network_interface[0].ip_address
    public_ip  = try(vm.network_interface[0].nat_ip_address, "")
    zone       = vm.zone
    vm_id      = vm.id
    disk_id    = vm.boot_disk[0].disk_id
  } }
}

output "alb_ip" {
  value = var.create_alb ? yandex_alb_load_balancer.site[0].listener[0].endpoint[0].address[0].external_ipv4_address[0].address : ""
}

output "snapshot_schedule_id" {
  value = yandex_compute_snapshot_schedule.daily.id
}
