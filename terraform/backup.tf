resource "yandex_compute_snapshot_schedule" "daily" {
  name = "diploma-daily-snapshots"

  schedule_policy {
    expression = var.snapshot_cron
  }

  retention_period = "168h0m0s"

  snapshot_spec {
    description = "Daily snapshot of a diploma VM boot disk"
    labels      = { project = "netology-diplom" }
  }

  disk_ids = [for vm in yandex_compute_instance.vm : vm.boot_disk[0].disk_id]
}
