# -----------------------------------------------------------------------------
# Data sources — descoberta de objetos vSphere pelo nome
# -----------------------------------------------------------------------------

data "vsphere_datacenter" "dc" {
  name = var.datacenter
}

data "vsphere_compute_cluster" "cluster" {
  name          = var.cluster
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_datastore" "ds" {
  name          = var.datastore
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_network" "net" {
  name          = var.network
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_virtual_machine" "template" {
  name          = var.template_name
  datacenter_id = data.vsphere_datacenter.dc.id
}

# -----------------------------------------------------------------------------
# Locals — tags mescladas e calculo de IPs
# -----------------------------------------------------------------------------

locals {
  # Tags do modulo mescladas com tags recebidas do environment
  tags = merge(var.tags, {
    module = "vm-vsphere"
  })

  # Calcula o IP de cada VM incrementando o ultimo octeto do IP base.
  # Ex.: ipv4_address_start = "10.10.1.10"
  #   VM index 0 -> "10.10.1.10"
  #   VM index 1 -> "10.10.1.11"
  ip_parts  = split(".", var.ipv4_address_start)
  ip_base   = tonumber(local.ip_parts[3])
  ip_prefix = join(".", slice(local.ip_parts, 0, 3))

  # Cloud-init userdata — injetado via guestinfo para o datasource VMware
  # O template e construido inline para manter o modulo autocontido
  userdata_template = <<-YAML
    #cloud-config
    users:
      - name: ${var.vm_user}
        sudo: ALL=(ALL) NOPASSWD:ALL
        shell: /bin/bash
        ssh_authorized_keys:
          - ${var.ssh_public_key}
    package_update: false
    package_upgrade: false
    runcmd:
      - systemctl restart ssh
  YAML
}

# -----------------------------------------------------------------------------
# Tags vSphere — categorias (uma por chave de tag) e tags (uma por valor)
#
# O provider vsphere implementa tags como objetos de primeira classe:
#   vsphere_tag_category  define o "namespace" da tag (ex.: "lab_id")
#   vsphere_tag           define o valor dentro da categoria (ex.: "lab-vmware-01")
#
# Cada categoria e criada com cardinality = "SINGLE" para garantir que cada
# VM tenha exatamente um valor por categoria (equivalente a key=value em AWS).
# -----------------------------------------------------------------------------

resource "vsphere_tag_category" "lab" {
  for_each = local.tags

  name             = each.key
  cardinality      = "SINGLE"
  associable_types = ["VirtualMachine"]
}

resource "vsphere_tag" "lab" {
  for_each = local.tags

  name        = each.value
  category_id = vsphere_tag_category.lab[each.key].id
}

# -----------------------------------------------------------------------------
# VMs — clone do template com customization spec Linux
# -----------------------------------------------------------------------------

resource "vsphere_virtual_machine" "vm" {
  count = var.vm_count

  # Nome: quando vm_count > 1, adiciona sufixo -01, -02 etc.
  name             = var.vm_count > 1 ? format("%s-%02d", var.vm_name, count.index + 1) : var.vm_name
  resource_pool_id = data.vsphere_compute_cluster.cluster.resource_pool_id
  datastore_id     = data.vsphere_datastore.ds.id
  guest_id         = data.vsphere_virtual_machine.template.guest_id

  num_cpus = var.num_cpus
  memory   = var.memory

  # Firmware herdado do template (bios ou efi)
  firmware = data.vsphere_virtual_machine.template.firmware

  # Tags vSphere — lista de IDs das vsphere_tag criadas acima
  tags = [for t in vsphere_tag.lab : t.id]

  network_interface {
    network_id   = data.vsphere_network.net.id
    adapter_type = data.vsphere_virtual_machine.template.network_interface_types[0]
  }

  # Disco principal redimensionado para var.disk_size
  disk {
    label            = "disk0"
    size             = var.disk_size
    eagerly_scrub    = data.vsphere_virtual_machine.template.disks[0].eagerly_scrub
    thin_provisioned = data.vsphere_virtual_machine.template.disks[0].thin_provisioned
  }

  # Clone a partir do template com customization spec Linux
  clone {
    template_uuid = data.vsphere_virtual_machine.template.id

    customize {
      linux_options {
        # Hostname identico ao nome da VM
        host_name = var.vm_count > 1 ? format("%s-%02d", var.vm_name, count.index + 1) : var.vm_name
        domain    = var.domain
        time_zone = var.timezone
      }

      # IP estatico: incrementa o ultimo octeto pelo indice
      network_interface {
        ipv4_address = format("%s.%d", local.ip_prefix, local.ip_base + count.index)
        ipv4_netmask = var.ipv4_netmask
      }

      ipv4_gateway    = var.ipv4_gateway
      dns_server_list = var.dns_servers
    }
  }

  # Cloud-init via guestinfo — datasource VMware (cloud-init >= 21.3)
  # O datasource VMware le metadata e userdata dos campos guestinfo.*
  extra_config = {
    "guestinfo.metadata" = base64encode(jsonencode({
      "instance-id"    = var.vm_count > 1 ? format("%s-%02d", var.vm_name, count.index + 1) : var.vm_name
      "local-hostname" = var.vm_count > 1 ? format("%s-%02d", var.vm_name, count.index + 1) : var.vm_name
    }))
    "guestinfo.metadata.encoding" = "base64"
    "guestinfo.userdata"          = base64encode(local.userdata_template)
    "guestinfo.userdata.encoding" = "base64"
  }

  # Aguardar VMware Tools responder (nao exige IP roteavel — lab isolado)
  wait_for_guest_net_timeout  = 10
  wait_for_guest_net_routable = false

  lifecycle {
    # Ignorar mudancas de annotation e template_uuid pos-clone
    ignore_changes = [
      annotation,
      clone[0].template_uuid,
    ]
  }

  # Garantir que as tags existam antes de criar as VMs
  depends_on = [
    vsphere_tag_category.lab,
    vsphere_tag.lab,
  ]
}
