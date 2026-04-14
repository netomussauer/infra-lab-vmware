# -----------------------------------------------------------------------------
# Credenciais vSphere — sensiveis, carregadas via TF_VAR_* ou terraform.tfvars
# -----------------------------------------------------------------------------

variable "vsphere_user" {
  description = "Usuario de autenticacao no vCenter (ex.: administrator@vsphere.local). Valor sensivel."
  type        = string
  sensitive   = true
}

variable "vsphere_password" {
  description = "Senha do usuario vSphere. Valor sensivel — nunca commitar em texto plano."
  type        = string
  sensitive   = true
}

variable "vsphere_server" {
  description = "Endereco IP ou FQDN do vCenter Server (sem https://)."
  type        = string
}

# -----------------------------------------------------------------------------
# Infraestrutura vSphere
# -----------------------------------------------------------------------------

variable "datacenter" {
  description = "Nome do datacenter no vSphere onde os recursos serao criados."
  type        = string
  default     = "dc-lab"
}

variable "cluster" {
  description = "Nome do cluster de compute ou hostname do host ESXi alvo."
  type        = string
  default     = "cluster-lab"
}

variable "datastore" {
  description = "Nome do datastore vSphere para armazenar os discos das VMs."
  type        = string
  default     = "datastore-lab"
}

variable "network_name" {
  description = "Nome do port group de rede vSphere ao qual as VMs serao conectadas."
  type        = string
  default     = "VM Network"
}

variable "template_name" {
  description = "Nome do template Ubuntu 22.04 no vCenter. Deve ter VMware Tools e cloud-init instalados."
  type        = string
  default     = "ubuntu-2204-template"
}

# -----------------------------------------------------------------------------
# Acesso SSH
# -----------------------------------------------------------------------------

variable "ssh_public_key" {
  description = "Conteudo da chave publica SSH (ex.: conteudo de ~/.ssh/id_ed25519_vsphere.pub). Valor sensivel."
  type        = string
  sensitive   = true
}

variable "ssh_private_key_path" {
  description = "Caminho local para a chave privada SSH utilizada pelo Ansible para conectar nas VMs."
  type        = string
  default     = "~/.ssh/id_ed25519_vsphere"
}

# -----------------------------------------------------------------------------
# Identificacao do laboratorio
# -----------------------------------------------------------------------------

variable "environment" {
  description = "Ambiente de execucao. Aceita apenas: dev, staging ou prod."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "O valor de environment deve ser 'dev', 'staging' ou 'prod'."
  }
}

variable "lab_id" {
  description = "Identificador unico do laboratorio. Aplicado como tag em todos os recursos."
  type        = string
  default     = "lab-vmware-01"
}

variable "lab_owner" {
  description = "Responsavel pelo laboratorio. Aplicado como tag em todos os recursos."
  type        = string
  default     = "jose.mussauer"
}

variable "project" {
  description = "Nome do projeto. Aplicado como tag em todos os recursos."
  type        = string
  default     = "infra-lab-vmware"
}

# -----------------------------------------------------------------------------
# Topologia K3s
# -----------------------------------------------------------------------------

variable "k3s_server_ip" {
  description = "Endereco IP estatico do no server K3s. Deve estar disponivel na subnet 10.10.1.0/24."
  type        = string
  default     = "10.10.1.10"
}

variable "k3s_agent_ips" {
  description = "Lista de enderecos IP estaticos para os nos agent K3s. O primeiro IP da lista e atribuido ao agent-01 e assim por diante."
  type        = list(string)
  default     = ["10.10.1.11", "10.10.1.12"]
}

variable "gateway" {
  description = "Gateway padrao da subnet das VMs K3s."
  type        = string
  default     = "10.10.1.1"
}
