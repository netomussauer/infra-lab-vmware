# -----------------------------------------------------------------------------
# Provider vSphere
# allow_unverified_ssl = true e aceitavel em laboratorio com certificado self-signed.
# Em producao, remover esta opcao e configurar CA confiavel.
# -----------------------------------------------------------------------------

provider "vsphere" {
  user                 = var.vsphere_user
  password             = var.vsphere_password
  vsphere_server       = var.vsphere_server
  allow_unverified_ssl = true
}

# -----------------------------------------------------------------------------
# Modulo: K3s Server
# 1 VM — 2 vCPU / 4 GB RAM / 30 GB disco
# IP: var.k3s_server_ip (default 10.10.1.10)
# -----------------------------------------------------------------------------

module "k3s_server" {
  source = "../../modules/vm-vsphere"

  vm_name   = "k3s-server"
  vm_count  = 1

  template_name = var.template_name
  datacenter    = var.datacenter
  cluster       = var.cluster
  datastore     = var.datastore
  network       = var.network_name

  num_cpus  = 2
  memory    = 4096
  disk_size = 30

  ipv4_address_start = var.k3s_server_ip
  ipv4_netmask       = 24
  ipv4_gateway       = var.gateway
  dns_servers        = ["8.8.8.8", "1.1.1.1"]

  vm_user        = "ubuntu"
  ssh_public_key = var.ssh_public_key
  domain         = "lab.local"
  timezone       = "America/Sao_Paulo"

  environment = var.environment
  tags        = local.common_tags
}

# -----------------------------------------------------------------------------
# Modulo: K3s Agents
# 2 VMs — 2 vCPU / 4 GB RAM / 50 GB disco cada
# IPs: var.k3s_agent_ips[0] = 10.10.1.11, var.k3s_agent_ips[1] = 10.10.1.12
#
# Nota: o modulo vm-vsphere incrementa o ultimo octeto a partir de
# ipv4_address_start, entao passamos o primeiro IP da lista como base.
# -----------------------------------------------------------------------------

module "k3s_agents" {
  source = "../../modules/vm-vsphere"

  vm_name  = "k3s-agent"
  vm_count = 2

  template_name = var.template_name
  datacenter    = var.datacenter
  cluster       = var.cluster
  datastore     = var.datastore
  network       = var.network_name

  num_cpus  = 2
  memory    = 4096
  disk_size = 50

  # IP base do primeiro agent; o modulo incrementa para o segundo agent
  ipv4_address_start = var.k3s_agent_ips[0]
  ipv4_netmask       = 24
  ipv4_gateway       = var.gateway
  dns_servers        = ["8.8.8.8", "1.1.1.1"]

  vm_user        = "ubuntu"
  ssh_public_key = var.ssh_public_key
  domain         = "lab.local"
  timezone       = "America/Sao_Paulo"

  environment = var.environment
  tags        = local.common_tags
}
