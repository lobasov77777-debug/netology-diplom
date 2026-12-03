variable "cloud_id" {
  type        = string
  description = "ID of the dedicated diploma cloud"
}
variable "folder_id" {
  type        = string
  description = "ID of the diploma folder"
}
variable "ssh_public_key_path" {
  type        = string
  description = "OpenSSH public key path"
  default     = "~/.ssh/netology-diplom.pub"
}
variable "admin_cidr" {
  type        = string
  description = "Public IPv4/CIDR of the SSH control host"
}
variable "preemptible" {
  type        = bool
  description = "Use economical preemptible VMs for installation/testing; set false for stable review if necessary"
  default     = true
}
variable "create_alb" {
  type        = bool
  description = "Enable the ALB only when web servers are ready to reduce billed hours"
  default     = false
}

variable "snapshot_cron" {
  type        = string
  description = "Daily snapshot time in UTC"
  default     = "0 2 * * *"
}