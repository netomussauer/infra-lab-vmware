# Referencia de Infraestrutura — infra-lab-vmware

Documento de referencia do ambiente VMware para o laboratorio lab-vmware-01.

---

## Identificacao do laboratorio

| Campo       | Valor            |
|-------------|------------------|
| lab_id      | lab-vmware-01    |
| lab_owner   | jose.mussauer    |
| environment | dev              |
| managed_by  | terraform        |
| project     | infra-lab-vmware |

---

## Acesso vCenter Server

| Parametro | Valor                         |
|-----------|-------------------------------|
| URL       | https://<VCENTER_IP>          |
| Porta     | 443 (HTTPS)                   |
| Protocolo | vSphere Client (HTML5) / REST |
| Auth      | SSO (Single Sign-On)          |
| Usuario   | administrator@vsphere.local   |

```bash
# Acesso via navegador
open https://<VCENTER_IP>

# Acesso via API REST (exemplo)
curl -k -u "administrator@vsphere.local:<SENHA>" \
  https://<VCENTER_IP>/api/vcenter/vm
```

## Acesso ESXi direto

| Parametro | Valor                  |
|-----------|------------------------|
| URL       | https://<ESXI_IP>      |
| Porta     | 443 (HTTPS)            |
| Auth      | root ou usuario local  |

---

## API vSphere — govc

O `govc` e a CLI oficial para interagir com a API vSphere. Instale em:
https://github.com/vmware/govmomi/releases

### Variaveis de ambiente necessarias

```bash
# Adicionar ao ~/.env.vsphere (nunca commitar)
export GOVC_URL="https://<VCENTER_IP>"
export GOVC_USERNAME="administrator@vsphere.local"
export GOVC_PASSWORD="<SENHA>"
export GOVC_INSECURE=1         # aceita certificado self-signed em lab
export GOVC_DATACENTER="dc-lab"
export GOVC_CLUSTER="cluster-lab"
export GOVC_DATASTORE="datastore-lab"
export GOVC_NETWORK="VM Network"
```

```bash
# Carregar
source ~/.env.vsphere
```

### Comandos govc de verificacao

```bash
# Listar datacenters
govc datacenter.info

# Listar clusters e hosts
govc find . -type ClusterComputeResource
govc find . -type HostSystem

# Listar datastores
govc datastore.info

# Listar port groups (redes)
govc network.info

# Listar templates disponíveis
govc find . -type VirtualMachine -name "*template*"

# Inspecionar template Ubuntu
govc vm.info ubuntu-2204-template

# Listar VMs do lab
govc find . -type VirtualMachine -name "k3s-*"

# Info detalhada de uma VM
govc vm.info k3s-server-01

# IP de uma VM
govc vm.ip k3s-server-01

# Listar custom attributes (tags)
govc fields.ls

# Ver tags de uma VM
govc object.collect -s -type VirtualMachine k3s-server-01 customValue
```

---

## Topologia de rede

### Redes disponiveis

| Nome           | CIDR             | VLAN | Port Group vSphere | Uso                        |
|----------------|------------------|------|--------------------|----------------------------|
| Management     | 192.168.1.0/24   | -    | Management Network | Acesso SSH, vCenter, ESXi  |
| VMs Lab        | 10.10.1.0/24     | -    | VM Network         | Trafego entre VMs K3s      |

### Enderecos reservados (VMs K3s)

| IP          | Hostname       | Funcao      |
|-------------|----------------|-------------|
| 10.10.1.1   | (gateway)      | Gateway     |
| 10.10.1.10  | k3s-server-01  | K3s Server  |
| 10.10.1.11  | k3s-agent-01   | K3s Agent   |
| 10.10.1.12  | k3s-agent-02   | K3s Agent   |

### Redes internas do K3s

| Rede         | CIDR           | Uso                      |
|--------------|----------------|--------------------------|
| Pod network  | 10.42.0.0/16   | Rede dos pods (Flannel)  |
| Service CIDR | 10.43.0.0/16   | ClusterIP dos services   |

---

## Inventario vSphere

### Datacenter

```
Datacenter: dc-lab
```

### Cluster / Host

```
Cluster: cluster-lab
```

Se o ambiente nao tiver cluster, usar o hostname do ESXi diretamente.

### Datastores

| Nome           | Tipo | Capacidade recomendada |
|----------------|------|------------------------|
| datastore-lab  | VMFS | >= 200 GB              |

### Port Groups

| Nome           | Tipo       | VLAN | Uso                     |
|----------------|------------|------|-------------------------|
| VM Network     | Standard   | -    | VMs K3s                 |

---

## Templates disponiveis

| Nome                   | OS            | Versao | VMware Tools | cloud-init |
|------------------------|---------------|--------|--------------|------------|
| ubuntu-2204-template   | Ubuntu Server | 22.04  | Obrigatorio  | Obrigatorio|

### Requisitos do template ubuntu-2204-template

O template deve ser preparado com:

```bash
# Dentro da VM que sera convertida em template

# 1. Atualizar o sistema
sudo apt update && sudo apt upgrade -y

# 2. Instalar open-vm-tools (VMware Tools open-source)
sudo apt install -y open-vm-tools cloud-init

# 3. Configurar cloud-init para vSphere (datasource VMware)
cat /etc/cloud/cloud.cfg.d/99-vsphere.cfg
# datasource_list: [VMware, NoCloud, None]

# 4. Limpar cloud-init para geracao limpa no clone
sudo cloud-init clean --logs --seed

# 5. Limpar historico e chaves SSH da maquina
sudo rm -f /etc/ssh/ssh_host_*
sudo truncate -s 0 /var/log/lastlog
history -c

# 6. Apagar a VM (nao desligar) para converter em template no vCenter
sudo poweroff
```

Apos o poweroff, no vCenter: clicar com botao direito na VM > Convert to Template.

---

## Credenciais

### Arquivo ~/.env.vsphere (nunca commitar)

```bash
# vSphere / Terraform
export TF_VAR_vsphere_server="<VCENTER_IP>"
export TF_VAR_vsphere_user="administrator@vsphere.local"
export TF_VAR_vsphere_password="<SENHA>"
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519_vsphere.pub)"

# govc
export GOVC_URL="https://<VCENTER_IP>"
export GOVC_USERNAME="administrator@vsphere.local"
export GOVC_PASSWORD="<SENHA>"
export GOVC_INSECURE=1
export GOVC_DATACENTER="dc-lab"
```

### Chave SSH para as VMs

```bash
# Gerar chave dedicada para este lab
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_vsphere -C "lab-vmware-01"

# Verificar
cat ~/.ssh/id_ed25519_vsphere.pub
```

---

## Checklist de pre-requisitos

Antes de executar `terraform plan` pela primeira vez, verificar:

- [ ] vCenter acessivel em https://<VCENTER_IP>
- [ ] Usuario vSphere com permissoes: criar/modificar/excluir VMs no datacenter/cluster/datastore
- [ ] Template `ubuntu-2204-template` disponivel no datacenter
- [ ] Port group `VM Network` configurado e acessivel
- [ ] Datastore `datastore-lab` com espaco suficiente (>= 200 GB livres)
- [ ] Chave SSH gerada em ~/.ssh/id_ed25519_vsphere
- [ ] Arquivo ~/.env.vsphere criado e carregado (`source ~/.env.vsphere`)
- [ ] Terraform >= 1.6.0 instalado (`terraform version`)
- [ ] Ansible >= 2.14 instalado (`ansible --version`)
- [ ] ansible-lint instalado (`ansible-lint --version`)
- [ ] govc instalado e funcionando (`govc version`)
- [ ] jq instalado (`jq --version`)
- [ ] Arquivo terraform.tfvars criado a partir do exemplo

### Verificacao rapida do ambiente

```bash
source ~/.env.vsphere

# Testar conectividade com vCenter via govc
govc about

# Testar que o template existe
govc vm.info ubuntu-2204-template

# Testar acesso SSH ao range de IPs (se VMs ja existirem)
for ip in 10.10.1.10 10.10.1.11 10.10.1.12; do
  ssh -i ~/.ssh/id_ed25519_vsphere -o ConnectTimeout=5 ubuntu@${ip} hostname 2>/dev/null \
    && echo "${ip}: OK" || echo "${ip}: INACESSIVEL"
done
```

---

## Solucao de problemas comuns

### Customization failed ao clonar template

- Verificar se VMware Tools esta instalado e rodando no template
- Verificar se o datasource cloud-init esta configurado para VMware
- Verificar se o template nao esta ligado (deve estar desligado para clone)

### Permission denied ao criar VMs

- Verificar permissoes do usuario vSphere no objeto Datacenter (recursivo)
- Permissoes necessarias: Virtual machine > Provisioning, Configuration, Interaction

### VM nao recebe IP estatico

- Verificar se a customization spec Linux foi aplicada corretamente
- Verificar se o VMware Tools esta respondendo: `govc vm.info <nome-vm>`
- Aguardar mais tempo: customization pode levar 2-5 minutos no primeiro boot

### Timeout no terraform apply

- Aumentar `timeout` no resource vsphere_virtual_machine (default 30min)
- Verificar se o datastore tem espaco suficiente
- Verificar logs do ESXi em /var/log/vmkernel.log

### K3s token nao encontrado

- Aguardar o server estar completamente Ready antes de executar 03-join-agents.yml
- O playbook 02-install-k3s-server.yml aguarda a porta 6443 e o node Ready
- Verificar: `sudo systemctl status k3s` no server

### Agents nao entram no cluster

- Verificar conectividade entre agents e server: `nc -zv 10.10.1.10 6443`
- Verificar se o token e o mesmo do server: `sudo cat /var/lib/rancher/k3s/server/node-token`
- Verificar firewall: portas 6443 (API), 8472 UDP (Flannel VXLAN), 10250 (kubelet)
