terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.52"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = true
}

# -----------------------------
# SSH Key
# -----------------------------
resource "tls_private_key" "adguard_container_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# -----------------------------
# Random root password
# -----------------------------
resource "random_password" "adguard_container_password" {
  length           = 16
  override_special = "_%@"
  special          = true
}

# -----------------------------
# Debian 13 LXC template
# -----------------------------
resource "proxmox_virtual_environment_file" "adguard_container_template" {
  content_type = "vztmpl"
  datastore_id = "local"
  node_name    = var.node

  source_file {
    path = "http://download.proxmox.com/images/system/debian-13-standard_13.1-2_amd64.tar.zst"
  }
}

# -----------------------------
# adguard LXC
# -----------------------------
resource "proxmox_virtual_environment_container" "AdGuard" {
  description   = "adguard LXC managed by Terraform"
  node_name     = var.node
  vm_id         = var.container_nbr
  started       = true
  unprivileged  = true


  initialization {
    hostname = var.hostname

    ip_config {
      ipv4 {
        address = var.container_ip
	      gateway = var.container_gateway
      }
    }

    user_account {
      keys     = [tls_private_key.adguard_container_key.public_key_openssh]
      password = random_password.adguard_container_password.result
    }
  }

  network_interface {
    name   = "veth0"
    bridge = "vmbr0"
  }

  operating_system { 
    template_file_id = proxmox_virtual_environment_file.adguard_container_template.id 
    type = "debian" 
  }
  cpu {
    cores = var.cpu_cores
  }

  memory {
    dedicated = var.mem_dedicated
    swap      = var.mem_swap
  }

  disk {
    datastore_id = var.disk_datastore_id
    size         = var.disk_size
  }

  features {
    nesting = true
  }
}

# -----------------------------
# Upload files + 
# Run bootstrap script using pct exec
# -----------------------------
resource "null_resource" "bootstrap_adguard" {
  depends_on = [
    proxmox_virtual_environment_container.AdGuard,
  ]

  provisioner "local-exec" {
    command = <<EOT
    pct push ${var.container_nbr} scripts/adguard_install.sh /root/adguard_install.sh
    pct exec ${var.container_nbr} -- bash /root/adguard_install.sh -o /opt
    pct push ${var.container_nbr} files/AdGuardHome.yaml /opt/AdGuardHome/AdGuardHome.yaml
    pct exec ${var.container_nbr} -- /opt/AdGuardHome/AdGuardHome -s restart
    EOT
  }
}

# -----------------------------
# Outputs
# -----------------------------
output "adguard_container_password" {
  value     = random_password.adguard_container_password.result
  sensitive = true
}

output "adguard_container_private_key" {
  value     = tls_private_key.adguard_container_key.private_key_pem
  sensitive = true
}

output "adguard_container_public_key" {
  value = tls_private_key.adguard_container_key.public_key_openssh
}
