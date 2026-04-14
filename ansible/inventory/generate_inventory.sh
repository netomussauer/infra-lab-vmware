#!/usr/bin/env bash
# =============================================================================
# generate_inventory.sh
#
# Gera o inventario Ansible (hosts.yml) a partir do Terraform output.
# Deve ser executado apos `terraform apply` no environment dev.
#
# Uso:
#   cd ansible/inventory
#   ./generate_inventory.sh
#
# Pre-requisitos:
#   - terraform apply concluido em terraform/environments/dev
#   - jq instalado
#   - python3 instalado
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_FILE="${SCRIPT_DIR}/hosts.yml.tpl"
OUTPUT_FILE="${SCRIPT_DIR}/hosts.yml"
TF_DIR="${SCRIPT_DIR}/../../terraform/environments/dev"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info()    { echo -e "${GREEN}[INFO]${NC} $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# -----------------------------------------------------------------------------
# Verificar pre-requisitos
# -----------------------------------------------------------------------------

for cmd in terraform jq python3; do
  if ! command -v "${cmd}" &>/dev/null; then
    log_error "Comando '${cmd}' nao encontrado. Instale antes de continuar."
    exit 1
  fi
done

if [[ ! -f "${TEMPLATE_FILE}" ]]; then
  log_error "Template nao encontrado: ${TEMPLATE_FILE}"
  exit 1
fi

if [[ ! -d "${TF_DIR}" ]]; then
  log_error "Diretorio Terraform nao encontrado: ${TF_DIR}"
  exit 1
fi

# -----------------------------------------------------------------------------
# Ler Terraform output
# -----------------------------------------------------------------------------

log_info "Lendo output do Terraform em: ${TF_DIR}"

pushd "${TF_DIR}" > /dev/null

if ! terraform output ansible_vars &>/dev/null 2>&1; then
  log_error "Output 'ansible_vars' nao encontrado. Execute 'terraform apply' primeiro."
  popd > /dev/null
  exit 1
fi

ANSIBLE_VARS_JSON=$(terraform output -raw ansible_vars)
popd > /dev/null

if [[ -z "${ANSIBLE_VARS_JSON}" ]]; then
  log_error "Output 'ansible_vars' esta vazio. Verifique o estado do Terraform."
  exit 1
fi

log_info "Output Terraform lido com sucesso."

# -----------------------------------------------------------------------------
# Parsear JSON com jq
# -----------------------------------------------------------------------------

SERVER_IP=$(echo "${ANSIBLE_VARS_JSON}"   | jq -r '.server_ip')
SERVER_NAME=$(echo "${ANSIBLE_VARS_JSON}" | jq -r '.server_name')
VM_USER=$(echo "${ANSIBLE_VARS_JSON}"     | jq -r '.vm_user')
SSH_KEY=$(echo "${ANSIBLE_VARS_JSON}"     | jq -r '.ssh_key_path')
CLUSTER_NAME=$(echo "${ANSIBLE_VARS_JSON}"| jq -r '.cluster_name')
LAB_ID=$(echo "${ANSIBLE_VARS_JSON}"      | jq -r '.lab_id')
ENVIRONMENT=$(echo "${ANSIBLE_VARS_JSON}" | jq -r '.environment')

# Extrair arrays de agents
AGENT_IPS_JSON=$(echo "${ANSIBLE_VARS_JSON}"   | jq -c '.agent_ips')
AGENT_NAMES_JSON=$(echo "${ANSIBLE_VARS_JSON}" | jq -c '.agent_names')

log_info "Server:      ${SERVER_NAME} (${SERVER_IP})"
log_info "Agents JSON: IPs=${AGENT_IPS_JSON} / Names=${AGENT_NAMES_JSON}"

# -----------------------------------------------------------------------------
# Gerar bloco de hosts agents com Python3 (YAML multiline indentado)
# -----------------------------------------------------------------------------

AGENT_HOSTS_BLOCK=$(python3 - <<PYEOF
import json, sys

agent_ips   = json.loads('${AGENT_IPS_JSON}')
agent_names = json.loads('${AGENT_NAMES_JSON}')
vm_user     = '${VM_USER}'
ssh_key     = '${SSH_KEY}'
cluster     = '${CLUSTER_NAME}'
lab_id      = '${LAB_ID}'
environment = '${ENVIRONMENT}'

lines = []
for name, ip in zip(agent_names, agent_ips):
    lines.append(f'        {name}:')
    lines.append(f'          ansible_host: "{ip}"')
    lines.append(f'          ansible_user: "{vm_user}"')
    lines.append(f'          ansible_ssh_private_key_file: "{ssh_key}"')
    lines.append(f'          k3s_role: agent')
    lines.append(f'          cluster_name: "{cluster}"')
    lines.append(f'          lab_id: "{lab_id}"')
    lines.append(f'          environment: "{environment}"')

print('\n'.join(lines))
PYEOF
)

if [[ -z "${AGENT_HOSTS_BLOCK}" ]]; then
  log_error "Nenhum agent encontrado no output do Terraform."
  exit 1
fi

# -----------------------------------------------------------------------------
# Substituir placeholders no template e gerar hosts.yml
#
# Usa python3 para substituicao segura (evita problemas com / e & no sed)
# -----------------------------------------------------------------------------

python3 - <<PYEOF
import re

with open('${TEMPLATE_FILE}', 'r') as f:
    content = f.read()

# O bloco de agents precisa de indentacao correta no YAML
# O placeholder {{AGENT_HOSTS_BLOCK}} esta dentro do nivel "hosts:" dos agents
agent_block = """${AGENT_HOSTS_BLOCK}"""

replacements = {
    '{{SERVER_IP}}':         '${SERVER_IP}',
    '{{SERVER_NAME}}':       '${SERVER_NAME}',
    '{{AGENT_HOSTS_BLOCK}}': agent_block,
    '{{VM_USER}}':           '${VM_USER}',
    '{{SSH_KEY}}':           '${SSH_KEY}',
    '{{CLUSTER_NAME}}':      '${CLUSTER_NAME}',
    '{{LAB_ID}}':            '${LAB_ID}',
    '{{ENVIRONMENT}}':       '${ENVIRONMENT}',
}

for placeholder, value in replacements.items():
    content = content.replace(placeholder, value)

with open('${OUTPUT_FILE}', 'w') as f:
    f.write(content)

print("Arquivo hosts.yml gerado com sucesso.")
PYEOF

# -----------------------------------------------------------------------------
# Validar YAML gerado
# -----------------------------------------------------------------------------

log_info "Validando YAML gerado..."

python3 -c "
import yaml, sys
try:
    with open('${OUTPUT_FILE}') as f:
        data = yaml.safe_load(f)
    print('YAML valido.')
    sys.exit(0)
except yaml.YAMLError as e:
    print(f'ERRO no YAML: {e}', file=sys.stderr)
    sys.exit(1)
"

# -----------------------------------------------------------------------------
# Resumo do inventario gerado
# -----------------------------------------------------------------------------

echo ""
log_info "============================================================"
log_info "Inventario gerado: ${OUTPUT_FILE}"
log_info "============================================================"
log_info "Cluster:     ${CLUSTER_NAME}"
log_info "Lab ID:      ${LAB_ID}"
log_info "Environment: ${ENVIRONMENT}"
log_info "Server:      ${SERVER_NAME} @ ${SERVER_IP}"

python3 - <<PYEOF
import json

agent_ips   = json.loads('${AGENT_IPS_JSON}')
agent_names = json.loads('${AGENT_NAMES_JSON}')
for name, ip in zip(agent_names, agent_ips):
    print(f"\033[0;32m[INFO]\033[0m Agent:       {name} @ {ip}")
PYEOF

echo ""
log_info "Proximo passo: ansible all -m ping"
