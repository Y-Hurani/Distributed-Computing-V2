# Interpret namespace and network name based on user name
locals {
  namespace = "${var.username}${var.namespace_ending}"
  network_name = "${var.username}${var.namespace_ending}/ds4eng"
}
data "harvester_image" "img" {
  display_name = var.img_display_name
  namespace    = "harvester-public"
}
data "harvester_ssh_key" "mysshkey" {
  name      = var.keyname
  namespace = local.namespace
}
data "harvester_ssh_key" "host_key" {
  name      = "host-key"
  namespace = local.namespace
}

data "harvester_ssh_key" "worker_key" {
  name      = "worker-key"
  namespace = local.namespace
}
data "harvester_ssh_key" "lecturer_key" {
  name      = "lecturer-key"
  namespace = local.namespace
}
resource "random_id" "secret" {
  byte_length = 5
}
resource "harvester_cloudinit_secret" "cloud-config" {
  name      = "cloud-config-${random_id.secret.hex}"
  namespace = local.namespace
  user_data = templatefile("cloud-init.tmpl.yml", {
      public_key_openssh = data.harvester_ssh_key.mysshkey.public_key
      public_key_host    = data.harvester_ssh_key.host_key.public_key
      public_key_worker  = data.harvester_ssh_key.worker_key.public_key
      public_key_lecturer = data.harvester_ssh_key.lecturer_key.public_key
    })
}
resource "harvester_virtualmachine" "host" {
  count = var.host
  name                 = "${var.username}-host-${random_id.secret.hex}"
  namespace            = local.namespace
  restart_after_update = true
  description = "Base VM"
  cpu    = 4
  memory = "8Gi"
  efi         = true
  secure_boot = false
  run_strategy    = "RerunOnFailure"
  hostname        = "${var.username}-host"
  reserved_memory = "100Mi"
  machine_type    = "q35"
  network_interface {
    name           = "nic-1"
    wait_for_lease = true
    type           = "bridge"
    network_name   = local.network_name
  }
  disk {
    name       = "rootdisk"
    type       = "disk"
    size       = "20Gi"
    bus        = "virtio"
    boot_order = 1
    image       = data.harvester_image.img.id
    auto_delete = true
  }
  cloudinit {
    user_data_secret_name = harvester_cloudinit_secret.cloud-config.name
  }
  labels = {
    "condenser.ingress/isEnabled"                      = "true"
    "condenser.ingress/isAllowed"                      = "true"
    "condenser.ingress.flask/hostname"                 = "${var.username}-flask"
    "condenser.ingress.flask/port"                     = "5000"
    "condenser.ingress.grafana/hostname"               = "${var.username}-grafana"
    "condenser.ingress.grafana/port"                   = "3000"
    "condenser.ingress.nodeexporter/hostname"          = "${var.username}-nodeexporter"
    "condenser.ingress.nodeexporter/port"              = "9100"
    "condenser.ingress.prometheus/hostname"            = "${var.username}-prometheus"
    "condenser.ingress.prometheus/port"                = "9090"
    "condenser.ingress.rabbit/hostname"                = "${var.username}-rabbit"
    "condenser.ingress.rabbit/port"                    = "15672"
    "condenser.ingress.${var.username}-host/hostname"  = "${var.username}-host"
    "condenser.ingress.sparkmaster/hostname"           = "${var.username}-spark"
    "condenser.ingress.sparkmaster/port"               = "8080"
  }
  timeouts {
    create = "20m"
    update = "20m"
    delete = "20m"
  }
}
resource "harvester_virtualmachine" "worker" {
  count = var.worker
  name = "${var.username}-worker-${format("%02d", count.index + 1)}-${random_id.secret.hex}"
  namespace            = local.namespace
  restart_after_update = true
  description = "Base VM"
  cpu    = 4
  memory = "32Gi"
  efi         = true
  secure_boot = false
  run_strategy    = "RerunOnFailure"
  hostname        = "${var.username}-worker${format("%01d", count.index + 1)}"
  reserved_memory = "100Mi"
  machine_type    = "q35"
  network_interface {
    name           = "nic-1"
    wait_for_lease = true
    type           = "bridge"
    network_name   = local.network_name
  }
  disk {
    name       = "rootdisk"
    type       = "disk"
    size       = "120Gi"
    bus        = "virtio"
    boot_order = 1
    image       = data.harvester_image.img.id
    auto_delete = true
  }
  cloudinit {
    user_data_secret_name = harvester_cloudinit_secret.cloud-config.name
  }
  labels = {
    "condenser.ingress/isEnabled"                                           = "true"
    "condenser.ingress/isAllowed"                                           = "true"
    "condenser.ingress.node/hostname"                                       = "${var.username}-node${count.index + 1}"
    "condenser.ingress.node/port"                                           = "9100"
    "condenser.ingress.${var.username}-worker${format("%01d", count.index + 1)}/hostname" = "${var.username}-worker${format("%01d", count.index + 1)}"
  }
  timeouts {
    create = "20m"
    update = "20m"
    delete = "20m"
  }
}
