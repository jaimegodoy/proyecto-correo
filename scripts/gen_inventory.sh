#!/usr/bin/env bash
# Genera inventory/hosts.ini a partir de instances.txt
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p inventory
awk '!/^#/ && NF { g[$3] = g[$3] $1 " ansible_host=" $2 "\n" }
     END { for (k in g) printf "[%s]\n%s\n", k, g[k] }' instances.txt > inventory/hosts.ini
echo "Inventario generado en inventory/hosts.ini"
cat inventory/hosts.ini
