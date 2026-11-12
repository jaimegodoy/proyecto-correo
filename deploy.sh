
#!/bin/bash

set -e

cd "$(dirname "$0")"

# Maquina que queremos desplegar
TARGET="${1:-mx1}"

# Imagen de Ubuntu
export BOX_IMAGE="${BOX_IMAGE:-bento/ubuntu-24.04}"

echo "========================================"
echo " DESPLIEGUE DEL PROYECTO DE CORREO"
echo "========================================"

echo "[1/4] Validando Vagrantfile..."
vagrant validate

echo "[2/4] Levantando maquinas..."

if [ "$TARGET" = "all" ]; then
    vagrant up
else
    vagrant up "$TARGET"
fi

echo "[3/4] Comprobando conexion con Ansible..."
ansible -i instances.txt "$TARGET" -m ping

echo "[4/4] Ejecutando playbook..."
ansible-playbook -i instances.txt site.yml --limit "$TARGET"

echo "========================================"
echo " DESPLIEGUE COMPLETADO CORRECTAMENTE"
echo "========================================"
