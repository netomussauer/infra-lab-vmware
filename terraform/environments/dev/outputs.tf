output "k3s_server_ip" {
  description = "Endereco IPv4 do no server K3s. Utilizado para acesso SSH e como K3S_URL nos agents."
  value        = module.k3s_server.vm_ip_addresses[0]
}

output "k3s_agent_ips" {
  description = "Lista de enderecos IPv4 dos nos agent K3s, na ordem de criacao (agent-01, agent-02)."
  value        = module.k3s_agents.vm_ip_addresses
}

output "k3s_server_name" {
  description = "Hostname do no server K3s conforme configurado no vSphere e na customization spec."
  value        = module.k3s_server.vm_names[0]
}

output "k3s_agent_names" {
  description = "Lista de hostnames dos nos agent K3s, na ordem de criacao."
  value        = module.k3s_agents.vm_names
}

output "ansible_vars" {
  description = "JSON completo com todas as informacoes necessarias para o script generate_inventory.sh gerar o inventario Ansible dinamicamente a partir do Terraform output."
  value = jsonencode({
    server_ip    = module.k3s_server.vm_ip_addresses[0]
    server_name  = module.k3s_server.vm_names[0]
    agent_ips    = module.k3s_agents.vm_ip_addresses
    agent_names  = module.k3s_agents.vm_names
    vm_user      = "ubuntu"
    ssh_key_path = var.ssh_private_key_path
    cluster_name = "k3s-lab-vmware"
    lab_id       = var.lab_id
    environment  = var.environment
  })
}
