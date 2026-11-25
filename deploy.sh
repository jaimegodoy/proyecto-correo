
#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

TARGET="${1:-all}"
MODE="${2:-base}"

NODES=(mx1 mx2 mail1 mail2 monitor)

# Validar argumentos
if [[ "$TARGET" != "all" ]]; then
    VALID=false

    for node in "${NODES[@]}"; do
        if [[ "$TARGET" == "$node" ]]; then
            VALID=true
        fi
    done

    if [[ "$VALID" != "true" ]]; then
        echo "Error: maquina desconocida: $TARGET"
        exit 1
    fi
fi

if [[ "$MODE" != "base" && "$MODE" != "full" ]]; then
    echo "Uso: ./deploy.sh [all|mx1|mx2|mail1|mail2|monitor] [base|full]"
    exit 1
fi

# Comprobar herramientas necesarias
for cmd in vagrant ansible ansible-playbook; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: falta instalar $cmd"
        exit 1
    fi
done

echo "======================================"
echo " PROYECTO CIMSI - SERVIDOR DE CORREO"
echo "======================================"
echo "Objetivo: $TARGET"
echo "Modo: $MODE"

echo "[1/5] Validando Vagrantfile"
vagrant validate

echo "[2/5] Arrancando maquinas"

if [[ "$TARGET" == "all" ]]; then
    vagrant up
else
    vagrant up "$TARGET"
fi

# Inventario temporal con claves reales de Vagrant
TEMP_INV=$(mktemp)
chmod 600 "$TEMP_INV"
trap 'rm -f "$TEMP_INV"' EXIT

declare -A IPS=(
    [mx1]=192.168.57.21
    [mx2]=192.168.57.22
    [mail1]=192.168.57.23
    [mail2]=192.168.57.24
    [monitor]=192.168.57.25
)

{
    echo "[mx]"
    for node in mx1 mx2; do
        key="$PWD/.vagrant/machines/$node/virtualbox/private_key"
        echo "$node ansible_host=${IPS[$node]} ansible_ssh_private_key_file=$key"
    done

    echo "[mail]"
    for node in mail1 mail2; do
        key="$PWD/.vagrant/machines/$node/virtualbox/private_key"
        echo "$node ansible_host=${IPS[$node]} ansible_ssh_private_key_file=$key"
    done

    echo "[monitoring]"
    key="$PWD/.vagrant/machines/monitor/virtualbox/private_key"
    echo "monitor ansible_host=${IPS[monitor]} ansible_ssh_private_key_file=$key"

    echo "[all:vars]"
    echo "ansible_user=vagrant"
    echo "ansible_python_interpreter=/usr/bin/python3"
} > "$TEMP_INV"

# Limitar desactivacion de comprobacion de host SSH
# exclusivamente a las maquinas locales de Vagrant
export ANSIBLE_HOST_KEY_CHECKING=False

echo "[3/5] Comprobando conectividad"

ansible all \
    -i "$TEMP_INV" \
    --limit "$TARGET" \
    -m ping

echo "[4/5] Seleccionando playbook"

if [[ "$MODE" == "full" ]]; then
    PLAYBOOK="site-full.yml"
else
    PLAYBOOK="site.yml"
fi

echo "[5/5] Ejecutando Ansible"

ansible-playbook \
    -i "$TEMP_INV" \
    "$PLAYBOOK" \
    --limit "$TARGET"

echo "======================================"
echo " DESPLIEGUE COMPLETADO"
echo "======================================"
