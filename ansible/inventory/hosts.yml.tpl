# =============================================================================
# hosts.yml.tpl — template do inventario Ansible
#
# Este arquivo NAO deve ser editado manualmente.
# Execute generate_inventory.sh para gerar hosts.yml a partir do Terraform output.
#
# Placeholders substituidos pelo script:
#   {{SERVER_IP}}          — IP do k3s-server
#   {{SERVER_NAME}}        — Hostname do k3s-server
#   {{AGENT_HOSTS_BLOCK}}  — Bloco YAML com todos os agents (indentado)
#   {{VM_USER}}            — Usuario SSH das VMs
#   {{SSH_KEY}}            — Caminho da chave SSH privada
#   {{CLUSTER_NAME}}       — Nome do cluster K3s
#   {{LAB_ID}}             — Identificador do laboratorio
#   {{ENVIRONMENT}}        — Ambiente (dev/staging/prod)
# =============================================================================

all:
  vars:
    ansible_python_interpreter: /usr/bin/python3
    lab_id: "{{LAB_ID}}"
    environment: "{{ENVIRONMENT}}"
    cluster_name: "{{CLUSTER_NAME}}"

  children:
    k3s_server:
      hosts:
        {{SERVER_NAME}}:
          ansible_host: "{{SERVER_IP}}"
          ansible_user: "{{VM_USER}}"
          ansible_ssh_private_key_file: "{{SSH_KEY}}"
          k3s_role: server
          cluster_name: "{{CLUSTER_NAME}}"
          lab_id: "{{LAB_ID}}"
          environment: "{{ENVIRONMENT}}"

    k3s_agents:
      hosts:
        {{AGENT_HOSTS_BLOCK}}

    k3s_cluster:
      children:
        k3s_server: {}
        k3s_agents: {}
