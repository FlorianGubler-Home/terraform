variable "overwrite_vm_base_image" {
  type = bool
  description = "Whether to overwrite the existing VM base image if it already exists"
  default = false
}

variable "vm_base_image_url" {
  type = string
  description = "URL of the base image to be used for the VMs"
  default = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
}

variable "pm_api_token_secret" {
  type        = string
  sensitive   = true
  description = "Proxmox API token secret"
}

variable "vm_password" {
  type        = string
  sensitive   = true
  description = "Default password for VMs"
}

variable "ssh_public_key" {
  type        = string
  description = "SSH public key for VM access"
  sensitive   = true
}

# Semaphore configuration
variable "semaphore_version" {
  type        = string
  description = "Semaphore version to install"
}

variable "semaphore_admin_password" {
  type        = string
  sensitive   = true
  description = "Semaphore admin user password"
}

variable "semaphore_db_password" {
  type        = string
  sensitive   = true
  description = "Semaphore database user password"
}

variable "semaphore_ssh_private_key" {
  type        = string
  sensitive   = true
  description = "Unencrypted SSH private key for the imported Semaphore project"

  validation {
    condition     = length(trimspace(var.semaphore_ssh_private_key)) > 0
    error_message = "The Semaphore SSH private key must not be empty."
  }
}

variable "ansible_vault_password" {
  type        = string
  sensitive   = true
  description = "Password used by Ansible to decrypt vaulted variables"
}

variable "authentik_cloudflare_token" {
  type        = string
  description = "Cloudflare DNS-01 API token for the Authentik hostname."
  sensitive   = true
}

variable "authentik_bootstrap_password" {
  type        = string
  description = "Initial Authentik akadmin password."
  sensitive   = true
  validation {
    condition     = length(var.authentik_bootstrap_password) >= 20 && !strcontains(var.authentik_bootstrap_password, "\u0000")
    error_message = "Use at least 20 characters without NUL characters."
  }
}
