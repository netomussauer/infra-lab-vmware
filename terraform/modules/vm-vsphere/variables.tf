variable "vm_name" {
  description = "Nome base da VM. Quando vm_count > 1, um sufixo numerico e adicionado (ex.: k3s-agent-01, k3s-agent-02)."
  type        = string
}

variable "vm_count" {
  description = "Quantidade de VMs a criar. Cada VM recebe um sufixo sequencial baseado em count.index + 1."
  type        = number
  default     = 1
}

variable "template_name" {
  description = "Nome do template de VM no vCenter utilizado como origem do clone. Deve ter VMware Tools e cloud-init instalados."
  type        = string
}

variable "datacenter" {
  description = "Nome do datacenter no vSphere onde as VMs serao criadas."
  type        = string
}

variable "cluster" {
  description = "Nome do cluster de compute ou hostname do host ESXi onde as VMs serao alocadas."
  type        = string
}

variable "datastore" {
  description = "Nome do datastore vSphere utilizado para armazenar os discos das VMs."
  type        = string
}

variable "network" {
  description = "Nome do port group de rede vSphere ao qual as VMs serao conectadas."
  type        = string
}

variable "num_cpus" {
  description = "Numero de vCPUs alocadas a cada VM."
  type        = number
  default     = 2
}

variable "memory" {
  description = "Quantidade de memoria RAM em MB alocada a cada VM."
  type        = number
  default     = 4096
}

variable "disk_size" {
  description = "Tamanho do disco principal em GB. O valor deve ser maior ou igual ao tamanho do disco no template."
  type        = number
  default     = 30
}

variable "ipv4_address_start" {
  description = "Endereco IP base para a primeira VM. VMs subsequentes incrementam o ultimo octeto pelo indice (ex.: 10.10.1.11 -> 10.10.1.12)."
  type        = string
}

variable "ipv4_netmask" {
  description = "Mascara de rede em notacao CIDR (ex.: 24 para /24)."
  type        = number
  default     = 24
}

variable "ipv4_gateway" {
  description = "Endereco IP do gateway padrao para as VMs."
  type        = string
}

variable "dns_servers" {
  description = "Lista de servidores DNS a configurar nas VMs."
  type        = list(string)
  default     = ["8.8.8.8", "1.1.1.1"]
}

variable "vm_user" {
  description = "Nome do usuario padrao criado pelo cloud-init nas VMs (utilizado para acesso SSH)."
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key" {
  description = "Chave publica SSH que sera autorizada para o usuario vm_user. Valor sensivel — nao logar."
  type        = string
  sensitive   = true
}

variable "domain" {
  description = "Dominio DNS das VMs utilizado na customization spec do vSphere."
  type        = string
  default     = "lab.local"
}

variable "tags" {
  description = "Mapa de tags a aplicar nos recursos vSphere. Deve conter as 5 tags obrigatorias: lab_id, lab_owner, environment, managed_by, project."
  type        = map(string)
  default     = {}
}

variable "environment" {
  description = "Ambiente de execucao das VMs (dev, staging ou prod). Utilizado na customization e nas tags."
  type        = string
}

variable "timezone" {
  description = "Timezone a configurar nas VMs via customization spec."
  type        = string
  default     = "America/Sao_Paulo"
}
