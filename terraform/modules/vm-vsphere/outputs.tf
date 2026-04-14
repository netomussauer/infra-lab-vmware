output "vm_names" {
  description = "Lista com os nomes de todas as VMs criadas pelo modulo, na ordem do count.index."
  value        = vsphere_virtual_machine.vm[*].name
}

output "vm_ids" {
  description = "Lista com os IDs (UUIDs vSphere) de todas as VMs criadas pelo modulo."
  value        = vsphere_virtual_machine.vm[*].id
}

output "vm_ip_addresses" {
  description = "Lista com os enderecos IPv4 configurados em cada VM, calculados a partir de ipv4_address_start + count.index."
  value = [
    for i in range(var.vm_count) :
    format("%s.%d", join(".", slice(split(".", var.ipv4_address_start), 0, 3)), tonumber(split(".", var.ipv4_address_start)[3]) + i)
  ]
}

output "vm_guest_id" {
  description = "Guest OS ID herdado do template (ex.: ubuntu64Guest). Util para auditoria de compatibilidade."
  value        = data.vsphere_virtual_machine.template.guest_id
}

output "ansible_inventory_vars" {
  description = "Mapa com todas as informacoes necessarias para o script generate_inventory.sh gerar o inventario Ansible. Contem nomes, IPs, usuario e caminho da chave SSH."
  value = {
    names        = vsphere_virtual_machine.vm[*].name
    ips          = [
      for i in range(var.vm_count) :
      format("%s.%d", join(".", slice(split(".", var.ipv4_address_start), 0, 3)), tonumber(split(".", var.ipv4_address_start)[3]) + i)
    ]
    vm_user      = var.vm_user
    vm_count     = var.vm_count
    environment  = var.environment
  }
}
