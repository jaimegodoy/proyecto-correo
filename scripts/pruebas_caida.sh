#!/usr/bin/env bash
# =============================================================================
# Pruebas de alta disponibilidad (Persona 4)
# Provoca caidas controladas de un nodo, comprueba que el servicio sigue y
# genera el informe docs/pruebas-caida.md (tiempos incluidos).
#
# Se ejecuta desde nodo5 (monitor), en la raiz del repositorio:
#   bash scripts/pruebas_caida.sh
#
# Requisitos: ssh por clave como ubuntu a las 5 VMs (sudo sin contrasena),
#             swaks, curl, dig. Lee las IPs de instances.txt.
# Variables: DOMINIO (cimsi.lab), USUARIO (usuario), PASS (Prueba123),
#            SSH_USER (ubuntu), ESPERA_REPLICA (20), INFORME (docs/pruebas-caida.md)
#
# Pase lo que pase, al terminar vuelve a arrancar todos los servicios parados.
# =============================================================================
set -u
cd "$(dirname "$0")/.."

DOMINIO=${DOMINIO:-cimsi.lab}
USUARIO=${USUARIO:-usuario}
PASS=${PASS:-Prueba123}
SSH_USER=${SSH_USER:-ubuntu}
ESPERA_REPLICA=${ESPERA_REPLICA:-20}
INFORME=${INFORME:-docs/pruebas-caida.md}
CUENTA="$USUARIO@$DOMINIO"
CA=${CA:-files/ca/ca.crt}

ip_of() { awk -v n="$1" '$1==n {print $2}' instances.txt; }
MX1=$(ip_of mx1); MX2=$(ip_of mx2); MAIL1=$(ip_of mail1); MAIL2=$(ip_of mail2); MON=$(ip_of monitor)

for cmd in swaks curl dig ssh; do
  command -v "$cmd" >/dev/null || { echo "Falta '$cmd': sudo apt install $cmd"; exit 1; }
done
for v in MX1 MX2 MAIL1 MAIL2 MON; do
  [ -n "${!v}" ] || { echo "No encuentro la IP de $v en instances.txt"; exit 1; }
done

OK=0; FALLOS=0; N=0
mkdir -p "$(dirname "$INFORME")"
{
  echo "# Pruebas de caida de un nodo – $(date '+%d/%m/%Y %H:%M')"
  echo
  echo "mx1 \`$MX1\` · mx2 \`$MX2\` · mail1 \`$MAIL1\` · mail2 \`$MAIL2\` · cuenta \`$CUENTA\`"
  echo
  echo "| Orden | Caida provocada | Que se hizo | Esperado | Resultado | Tiempo |"
  echo "|---|---|---|---|---|---|"
} > "$INFORME"

fila()  { N=$((N+1)); echo "| $N | $1 | $2 | $3 | $4 | $5 |" >> "$INFORME"; }
pasa()  { printf '\e[32m  [OK] %s (%ss)\e[0m\n' "$1" "$5"; OK=$((OK+1)); fila "$1" "$2" "$3" "✅ OK" "$5 s"; }
falla() { printf '\e[31m  [FALLO] %s (%ss)\e[0m\n' "$1" "$5"; FALLOS=$((FALLOS+1)); fila "$1" "$2" "$3" "❌ FALLO${4:+: $4}" "$5 s"; }

rsh() { ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$SSH_USER@$1" "$2"; }
parar()   { rsh "$1" "sudo systemctl stop $2"; }
arrancar(){ rsh "$1" "sudo systemctl start $2"; }

# Al salir (bien, mal o con Ctrl+C) se restaura todo
restaurar() {
  echo "== Restaurando servicios =="
  arrancar "$MX1" postfix;  arrancar "$MX1" haproxy
  arrancar "$MAIL1" dovecot; arrancar "$MAIL2" dovecot
  arrancar "$MX2" postfix;  arrancar "$MX2" haproxy
}
trap restaurar EXIT

id_unico() { echo "caida-$(date +%s)-$RANDOM"; }
enviar() {   # servidor asunto
  swaks --silent 2 --server "$1" --tls-optional --from "prueba@$DOMINIO" --to "$CUENTA" \
        --h-Subject "$2" --body "Prueba de alta disponibilidad" >/dev/null 2>&1
}
# Busca un asunto en la INBOX de un servidor (IP:puerto) por IMAPS, reintentando
buscar() {   # destino asunto segundos_max
  local fin=$(( $(date +%s) + ${3:-15} ))
  while [ "$(date +%s)" -le "$fin" ]; do
    curl -sk --max-time 8 --user "$CUENTA:$PASS" "imaps://$1/INBOX" \
         -X "SEARCH SUBJECT \"$2\"" 2>/dev/null | grep -qE 'SEARCH [0-9]+' && return 0
    sleep 2
  done
  return 1
}
login_imaps() { curl -sk --max-time 8 --user "$CUENTA:$PASS" "imaps://$1/" >/dev/null 2>&1; }
t0() { T0=$(date +%s); }
dt() { echo $(( $(date +%s) - T0 )); }

echo "== 0. Estado inicial =="
dig +short @"$MON" MX "$DOMINIO" | sort
echo "backend: $(dig +short @"$MON" A "backend.$DOMINIO" | xargs)"
echo "imap:    $(dig +short @"$MON" A "imap.$DOMINIO" | xargs)"
for h in "$MAIL1" "$MAIL2"; do echo "--- replicator en $h"; rsh "$h" "sudo doveadm replicator status '*'" | head -5; done

# -----------------------------------------------------------------------------
echo "== 1. Cae el MX principal (postfix en mx1) =="
A=$(id_unico); t0
parar "$MX1" postfix
if enviar "$MX2" "$A" && { buscar "$MAIL1" "$A" 20 || buscar "$MAIL2" "$A" 20; }; then
  pasa "MX principal (mx1)" "stop postfix en mx1; swaks a mx2" "Entra por mx2 y llega al buzon" "" "$(dt)"
else
  falla "MX principal (mx1)" "stop postfix en mx1; swaks a mx2" "Entra por mx2 y llega al buzon" "no llego" "$(dt)"
fi
arrancar "$MX1" postfix

# -----------------------------------------------------------------------------
echo "== 2. Cae un backend (dovecot en mail1) =="
A2=$(id_unico); t0
parar "$MAIL1" dovecot
if enviar "$MX1" "$A2" && buscar "$MAIL2" "$A2" 60; then
  pasa "Backend (mail1)" "stop dovecot en mail1; swaks a mx1" "Postfix usa la otra IP de backend y entrega en mail2" "" "$(dt)"
else
  falla "Backend (mail1)" "stop dovecot en mail1; swaks a mx1" "Postfix usa la otra IP de backend y entrega en mail2" "no esta en mail2 (mirar postqueue -p en mx1)" "$(dt)"
fi

# -----------------------------------------------------------------------------
echo "== 4. IMAP con un nodo caido (mail1 sigue parado) =="
t0
sleep 8   # HAProxy necesita fall*inter (~6 s) para marcar mail1 como caido
ESTADO=$(rsh "$MX1" "curl -s 'http://127.0.0.1:8404/stats;csv' | awk -F, '\$1==\"imaps_nodos\" && \$2==\"mail1\" {print \$18}'")
if login_imaps "$MX1:993" && login_imaps "$MX1:993" && [ "${ESTADO:-}" = "DOWN" ]; then
  pasa "IMAP con un nodo caido" "mail1 parado; login IMAPS en mx1:993" "HAProxy marca mail1 DOWN y conecta a mail2" "" "$(dt)"
else
  falla "IMAP con un nodo caido" "mail1 parado; login IMAPS en mx1:993" "HAProxy marca mail1 DOWN y conecta a mail2" "estado mail1=${ESTADO:-?}" "$(dt)"
fi

# -----------------------------------------------------------------------------
echo "== 3. Recuperacion de mail1 y replica =="
t0
arrancar "$MAIL1" dovecot
sleep 5; rsh "$MAIL2" "sudo doveadm replicator replicate -f $CUENTA" >/dev/null 2>&1
if buscar "$MAIL1" "$A2" "$((ESPERA_REPLICA * 3))"; then
  pasa "Recuperacion y replica" "start dovecot en mail1; buscar el correo de la prueba 2" "El correo recibido en mail2 aparece en mail1" "" "$(dt)"
else
  falla "Recuperacion y replica" "start dovecot en mail1; buscar el correo de la prueba 2" "El correo recibido en mail2 aparece en mail1" "no replicado (doveadm replicator status)" "$(dt)"
fi

# -----------------------------------------------------------------------------
echo "== 5. Cae un balanceador (haproxy en mx1) =="
t0
parar "$MX1" haproxy
IPS_IMAP=$(dig +short @"$MON" A "imap.$DOMINIO" | sort | xargs)
NIPS=$(echo "$IPS_IMAP" | wc -w)
# El cliente conoce las dos IPs de imap; curl prueba la siguiente si una rechaza la conexion
if [ "$NIPS" -lt 2 ]; then
  falla "Balanceador (HAProxy en mx1)" "stop haproxy en mx1; IMAPS a imap.$DOMINIO" "El cliente usa la otra IP de imap (mx2)" "imap solo resuelve a '$IPS_IMAP' (falta imap -> mx1 y mx2 en el DNS)" "$(dt)"
elif curl -sk --max-time 15 --resolve "imap.$DOMINIO:993:${IPS_IMAP// /,}" \
          --user "$CUENTA:$PASS" "imaps://imap.$DOMINIO/" >/dev/null 2>&1; then
  pasa "Balanceador (HAProxy en mx1)" "stop haproxy en mx1; IMAPS a imap.$DOMINIO" "El cliente usa la otra IP de imap (mx2)" "" "$(dt)"
else
  falla "Balanceador (HAProxy en mx1)" "stop haproxy en mx1; IMAPS a imap.$DOMINIO" "El cliente usa la otra IP de imap (mx2)" "sin conexion (imap=$IPS_IMAP)" "$(dt)"
fi
arrancar "$MX1" haproxy

# -----------------------------------------------------------------------------
echo "== 6. Doble fallo controlado (mx1 entero y mail1) =="
A6=$(id_unico); t0
parar "$MX1" postfix; parar "$MX1" haproxy; parar "$MAIL1" dovecot
if enviar "$MX2" "$A6" && buscar "$MX2:993" "$A6" 60; then
  pasa "Doble fallo (mx1 y mail1)" "stop postfix+haproxy en mx1 y dovecot en mail1; enviar por mx2 y leer por mx2:993" "Funciona por mx2, mail2 y HAProxy de mx2" "" "$(dt)"
else
  falla "Doble fallo (mx1 y mail1)" "stop postfix+haproxy en mx1 y dovecot en mail1; enviar por mx2 y leer por mx2:993" "Funciona por mx2, mail2 y HAProxy de mx2" "" "$(dt)"
fi
arrancar "$MX1" postfix; arrancar "$MX1" haproxy; arrancar "$MAIL1" dovecot
sleep 5; rsh "$MAIL2" "sudo doveadm replicator replicate -f $CUENTA" >/dev/null 2>&1
echo "   (esperando a que mail1 recupere el correo de la prueba 6)"
buscar "$MAIL1" "$A6" "$((ESPERA_REPLICA * 3))" && echo "   replicado en mail1" || echo "   AVISO: aun no esta en mail1"

# -----------------------------------------------------------------------------
{
  echo
  echo "**Resultado:** $OK correctas, $FALLOS fallidas."
  echo
  echo "Estado final de la replica:"
  echo
  echo '```'
  rsh "$MAIL1" "sudo doveadm replicator status '*'" 2>&1 | head -10
  echo '```'
} >> "$INFORME"
echo
echo "Resultado: $OK correctas, $FALLOS fallidas. Informe en $INFORME"
[ "$FALLOS" -eq 0 ]
