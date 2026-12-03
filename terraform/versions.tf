terraform {
  required_version = ">= 1.5.7"
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "= 0.257.0"
    }
  }
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = "ru-central1-a"
}