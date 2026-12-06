#!/usr/bin/env bash
# deploy.sh - punto de entrada unico del proyecto
# Uso: ./deploy.sh {deps|inv|ping|syntax|check|run} [proxmox|vagrant] [opciones extra]
set -euo pipefail
cd "$(dirname "$0")"

ACCION="${1:-ayuda}"
ENTORNO="${2:-proxmox}"
EXTRA=(-e "@vars/entorno_${ENTORNO}.yml")
RESTO=("${@:3}")

case "$ACCION" in
  deps)   ansible-galaxy collection install -r requirements.yml ;;
  inv)    ./scripts/gen_inventory.sh ;;
  ping)   ansible all "${EXTRA[@]}" -m ping ;;
  syntax) for pb in site.yml playbooks/*.yml; do
            echo ">> $pb"; ansible-playbook --syntax-check "${EXTRA[@]}" "$pb"
          done ;;
  check)  ansible-playbook "${EXTRA[@]}" site.yml --check --diff "${RESTO[@]}" ;;
  run)    ansible-playbook "${EXTRA[@]}" site.yml "${RESTO[@]}" ;;
  *)      echo "Uso: ./deploy.sh {deps|inv|ping|syntax|check|run} [proxmox|vagrant] [opciones]"
          exit 1 ;;
esac
