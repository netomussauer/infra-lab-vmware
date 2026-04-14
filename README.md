# infra-lab-vmware

Laboratorio de infraestrutura on-premises em VMware vSphere/ESXi provisionando um
cluster Kubernetes leve com **K3s**, gerenciado inteiramente por Infrastructure as Code.

**Stack:** K3s · containerd · Flannel (VXLAN) · Traefik · Ubuntu 22.04 LTS  
**IaC:** Terraform >= 1.6.0 · Ansible >= 2.14  
**Provider:** hashicorp/vsphere ~> 2.6

---

## Por que K3s?

### Levantamento comparativo: opcoes de Kubernetes para lab on-premises

| Criterio                  | K3s              | kubeadm          | MicroK8s         | Docker Swarm     |
|---------------------------|------------------|------------------|------------------|------------------|
| RAM minima (server)       | 512 MB           | 2 GB             | 540 MB           | 256 MB           |
| RAM minima (worker)       | 200 MB           | 1 GB             | 200 MB           | 256 MB           |
| Instalacao                | Single binary    | Multi-step       | Snap package     | CLI nativo       |
| CNI incluido              | Flannel          | Nenhum           | Calico           | Overlay interno  |
| Ingress incluido          | Traefik          | Nenhum           | Nginx            | Nenhum           |
| StorageClass incluida     | local-path       | Nenhum           | hostpath         | Nenhum           |
| HA nativo                 | Embedded etcd    | Stacked etcd     | Dqlite           | Raft interno     |
| Conformidade CNCF         | Sim              | Sim              | Sim              | Nao (nao e K8s)  |
| Atualizacao               | In-place simples | Manual complexo  | snap refresh     | N/A              |
| Dependencias externas     | Nenhuma          | containerd+kubeadm| snapd           | Docker Engine    |
| Ideal para                | Lab/Edge/IoT     | Producao full    | Dev local        | Apps legadas     |

### Decisao

Para este laboratorio VMware com recursos limitados (6 vCPU / 12 GB RAM total),
o **K3s** e a escolha ideal porque:

1. Menor footprint: o server roda confortavelmente com 2 vCPU / 4 GB RAM
2. Batteries-included: nao e preciso configurar CNI, Ingress ou StorageClass separadamente
3. Single binary: instalacao e atualizacao sem gerenciador de pacotes externo
4. HA com embedded etcd: possibilidade de escalar para multi-server sem etcd externo
5. Conformidade total com a API Kubernetes: workloads portaveis para qualquer cluster K8s

---

## Topologia do cluster

| Hostname       | IP         | vCPU | RAM    | Disco | Funcao        |
|----------------|------------|------|--------|-------|---------------|
| k3s-server-01  | 10.10.1.10 | 2    | 4096MB | 30GB  | K3s Server    |
| k3s-agent-01   | 10.10.1.11 | 2    | 4096MB | 50GB  | K3s Agent     |
| k3s-agent-02   | 10.10.1.12 | 2    | 4096MB | 50GB  | K3s Agent     |

**Total:** 6 vCPU / 12 GB RAM / 130 GB storage

### Redes

| Rede            | CIDR             | Uso                         |
|-----------------|------------------|-----------------------------|
| Management      | 192.168.1.0/24   | Acesso SSH, vCenter, ESXi   |
| VMs lab         | 10.10.1.0/24     | Trafego entre VMs K3s       |
| Pod network     | 10.42.0.0/16     | Rede interna dos pods       |
| Service CIDR    | 10.43.0.0/16     | ClusterIP dos services      |

---

## Estrutura de diretorios

```
infra-lab-vmware/
├── .gitignore
├── .claudecode.md                  ← instrucoes para o assistente IA
├── README.md                       ← este arquivo
├── README.infrastructure.md        ← referencia do ambiente VMware
├── terraform/
│   ├── modules/
│   │   └── vm-vsphere/             ← modulo reutilizavel de VM vSphere
│   │       ├── main.tf
│   │       ├── variables.tf
│   │       ├── outputs.tf
│   │       └── versions.tf
│   └── environments/
│       └── dev/                    ← ambiente de laboratorio
│           ├── main.tf
│           ├── variables.tf
│           ├── locals.tf
│           ├── outputs.tf
│           ├── versions.tf
│           ├── backend.tf
│           └── terraform.tfvars.example
└── ansible/
    ├── ansible.cfg
    ├── site.yml                    ← orquestrador principal
    ├── group_vars/
    │   └── all.yml
    ├── inventory/
    │   ├── hosts.yml.tpl           ← template do inventario
    │   └── generate_inventory.sh  ← gerador a partir do Terraform output
    ├── roles/
    │   └── k3s/                    ← role de instalacao K3s
    │       ├── defaults/main.yml
    │       ├── vars/main.yml
    │       ├── tasks/
    │       ├── handlers/main.yml
    │       ├── templates/
    │       ├── files/
    │       └── meta/main.yml
    └── playbooks/
        ├── 01-prepare-nodes.yml
        ├── 02-install-k3s-server.yml
        ├── 03-join-agents.yml
        └── 04-post-install.yml
```

---

## Pre-requisitos

### Ferramentas locais

```bash
# Terraform
terraform version   # >= 1.6.0

# Ansible
ansible --version   # >= 2.14
ansible-lint --version

# govc (CLI vSphere)
govc version

# jq
jq --version
```

### Ambiente VMware

- vCenter Server acessivel em `https://<VCENTER_IP>`
- Template `ubuntu-2204-template` com VMware Tools e cloud-init instalados
- Datacenter, Cluster, Datastore e Port group configurados
- Usuario vSphere com permissoes de criacao de VM

Consulte `README.infrastructure.md` para detalhes completos.

---

## Fluxo de execucao

### 0. Configurar credenciais

```bash
# Criar arquivo de credenciais (nunca commitar este arquivo)
cat > ~/.env.vsphere << 'EOF'
export TF_VAR_vsphere_server="<VCENTER_IP>"
export TF_VAR_vsphere_user="administrator@vsphere.local"
export TF_VAR_vsphere_password="<SENHA>"
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519_vsphere.pub)"
export GOVC_URL="https://<VCENTER_IP>"
export GOVC_USERNAME="administrator@vsphere.local"
export GOVC_PASSWORD="<SENHA>"
export GOVC_INSECURE=1
EOF

source ~/.env.vsphere
```

### 1. Configurar variaveis Terraform

```bash
cp terraform/environments/dev/terraform.tfvars.example \
   terraform/environments/dev/terraform.tfvars
# Editar terraform.tfvars com os valores reais do seu ambiente
```

### 2. Provisionar VMs com Terraform

```bash
cd terraform/environments/dev

terraform fmt -recursive -check
terraform init
terraform validate

# OBRIGATORIO: revisar o plano antes de aplicar
terraform plan -out=tfplan.binary
terraform show -json tfplan.binary | jq .

# Aplicar apenas apos revisar o plano
terraform apply tfplan.binary
```

### 3. Gerar inventario Ansible

```bash
cd ../../ansible/inventory
chmod +x generate_inventory.sh
./generate_inventory.sh
```

### 4. Verificar conectividade

```bash
cd ..
ansible all -m ping
```

### 5. Executar configuracao

```bash
# Validar antes de executar
ansible-playbook site.yml --syntax-check
ansible-lint --profile production site.yml

# Dry-run
ansible-playbook site.yml --check --diff

# Execucao completa
ansible-playbook site.yml
```

### 6. Verificar cluster

```bash
# No k3s-server-01
ssh ubuntu@10.10.1.10
sudo kubectl get nodes -o wide
sudo kubectl get pods -A
```

---

## Operacoes comuns

### Destruir o ambiente (REQUER CONFIRMACAO)

```bash
cd terraform/environments/dev

# Revisar o que sera destruido
terraform plan -destroy -out=tfplan-destroy.binary
terraform show -json tfplan-destroy.binary | jq .

# Destruir APENAS apos confirmacao explicita
terraform apply tfplan-destroy.binary
```

### Re-executar apenas configuracao Ansible

```bash
cd ansible
ansible-playbook site.yml --tags k3s_install
ansible-playbook site.yml --tags k3s_config
```

### Atualizar K3s

```bash
cd ansible
ansible-playbook site.yml --tags k3s_install \
  -e "k3s_version=v1.30.0+k3s1"
```

---

## Identificacao do laboratorio

| Campo       | Valor               |
|-------------|---------------------|
| lab_id      | lab-vmware-01       |
| lab_owner   | jose.mussauer       |
| environment | dev                 |
| managed_by  | terraform / ansible |
| project     | infra-lab-vmware    |

---

## Changelog

| Data       | Versao | Descricao                                              |
|------------|--------|--------------------------------------------------------|
| 2026-04-14 | 1.0.0  | Criacao inicial do projeto (K3s em VMware vSphere)     |
