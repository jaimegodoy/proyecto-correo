#!/usr/bin/env bash
# =============================================================================
# Pruebas de Dovecot, envío, recepción y spam (persona 3)
# Sigue la tabla de casos de la guía (apartado 3.4) y genera el informe
# docs/pruebas-dovecot.md con los resultados.
#
# Solo Dovecot (desde monitor, contra mail1):  ./scripts/pruebas_correo.sh
# Con réplica (persona 4):           SERVIDOR2=192.168.211.6 ./scripts/pruebas_correo.sh
# Flujo completo (con MX y Rspamd):  MX=192.168.211.3 ./scripts/pruebas_correo.sh
#
# Variables: DOMINIO (cimsi.lab), SERVIDOR (192.168.211.5 = mail1), SERVIDOR2, MX,
#            CA (ruta a ca.crt de la persona 2 para verificar TLS),
#            U1/U2 (usuario/ana), PASS (Prueba123), INFORME (docs/pruebas-dovecot.md)
# Requisitos: swaks curl openssl
# =============================================================================
set -u

DOMINIO=${DOMINIO:-cimsi.lab}
SERVIDOR=${SERVIDOR:-192.168.211.5}
SERVIDOR2=${SERVIDOR2:-}
MX=${MX:-}
CA=${CA:-}
U1=${U1:-usuario}; U2=${U2:-ana}; PASS=${PASS:-Prueba123}
A1="$U1@$DOMINIO"; A2="$U2@$DOMINIO"
ESPERA=${ESPERA:-3}
INFORME=${INFORME:-docs/pruebas-dovecot.md}

OK=0; FALLOS=0; N=0
mkdir -p "$(dirname "$INFORME")"
{
  echo "# Pruebas de Dovecot – $(date '+%d/%m/%Y %H:%M')"
  echo
  echo "Servidor: \`$SERVIDOR\`${SERVIDOR2:+ · réplica: \`$SERVIDOR2\`}${MX:+ · MX: \`$MX\`} · dominio: \`$DOMINIO\`"
  echo
  echo "| # | Caso | Esperado | Resultado |"
  echo "|---|---|---|---|"
} > "$INFORME"

fila()  { N=$((N+1)); echo "| $N | $1 | $2 | $3 |" >> "$INFORME"; }
pasa()  { printf '\e[32m  [OK]    %s\e[0m\n' "$1"; OK=$((OK+1));         fila "$1" "$2" "✅ OK"; }
falla() { printf '\e[31m  [FALLO] %s\e[0m\n' "$1"; FALLOS=$((FALLOS+1)); fila "$1" "$2" "❌ FALLO"; }
info()  { printf '\e[33m  [INFO]  %s\e[0m\n' "$1";                       fila "$1" "$2" "ℹ️ $3"; }
id_unico() { echo "prueba-$(date +%s)-$RANDOM"; }
buscar_imap() {  # servidor usuario carpeta asunto
  curl -sk --max-time 10 --user "$2:$PASS" "imaps://$1/$3" \
       -X "SEARCH SUBJECT \"$4\"" | grep -qE 'SEARCH [0-9]+'
}
lmtp() { swaks --silent 2 --protocol LMTP --server "$SERVIDOR" --port 24 "$@" >/dev/null 2>&1; }

for cmd in swaks curl openssl; do
  command -v "$cmd" >/dev/null || { echo "Falta '$cmd': sudo apt install $cmd"; exit 1; }
done

echo "== TLS y puertos en $SERVIDOR =="
for puerto in 993 995; do
  if [ -n "$CA" ]; then
    salida=$(echo | timeout 5 openssl s_client -connect "$SERVIDOR:$puerto" -CAfile "$CA" 2>/dev/null)
    echo "$salida" | grep -q "Verify return code: 0" \
      && pasa "TLS en $puerto verificado con la CA" "Verify return code: 0" \
      || falla "TLS en $puerto verificado con la CA" "Verify return code: 0"
  else
    echo | timeout 5 openssl s_client -connect "$SERVIDOR:$puerto" 2>/dev/null | grep -q "BEGIN CERTIFICATE" \
      && pasa "TLS en $puerto (sin verificar CA)" "Certificado presentado" \
      || falla "TLS en $puerto (sin verificar CA)" "Certificado presentado"
  fi
done
for puerto in 143 110; do
  if timeout 3 bash -c "</dev/tcp/$SERVIDOR/$puerto" 2>/dev/null; then
    falla "Puerto $puerto cerrado" "Sin conexión (solo 993/995)"
  else
    pasa "Puerto $puerto cerrado" "Sin conexión (solo 993/995)"
  fi
done

echo "== Autenticación =="
curl -sk --max-time 10 --user "$A1:$PASS" "imaps://$SERVIDOR/" >/dev/null \
  && pasa "Auth correcta ($A1)" "auth succeeded" || falla "Auth correcta ($A1)" "auth succeeded"
curl -sk --max-time 10 --user "$A1:mala" "imaps://$SERVIDOR/" >/dev/null 2>&1 \
  && falla "Auth incorrecta" "auth failed" || pasa "Auth incorrecta" "auth failed"

echo "== Recepción por LMTP =="
ASUNTO=$(id_unico)
lmtp --from "prueba@$DOMINIO" --to "$A1" --h-Subject "$ASUNTO" \
  && sleep "$ESPERA" && buscar_imap "$SERVIDOR" "$A1" INBOX "$ASUNTO" \
  && pasa "Entrega por LMTP y lectura IMAPS" "Mensaje en INBOX" \
  || falla "Entrega por LMTP y lectura IMAPS" "Mensaje en INBOX"

lmtp --from "prueba@$DOMINIO" --to "noexiste@$DOMINIO" --h-Subject "noexiste" \
  && falla "Usuario inexistente por LMTP" "Rechazo 550 5.1.1" \
  || pasa "Usuario inexistente por LMTP" "Rechazo 550 5.1.1"

curl -sk --max-time 10 --user "$A1:$PASS" "pop3s://$SERVIDOR/" | grep -qE '^[0-9]+ [0-9]+' \
  && pasa "Lectura POP3S" "STAT/LIST con 1 o más" || falla "Lectura POP3S" "STAT/LIST con 1 o más"

echo "== Regla de spam (Sieve) =="
for cab in "X-Spam: Yes" "X-Spam-Status: Yes, score=15.0"; do
  ASUNTO=$(id_unico)
  lmtp --from "spam@example.com" --to "$A1" --h-Subject "$ASUNTO" --header "$cab" \
    && sleep "$ESPERA" && buscar_imap "$SERVIDOR" "$A1" Junk "$ASUNTO" \
    && pasa "Cabecera '$cab' va a Junk" "Mensaje en Junk" \
    || falla "Cabecera '$cab' va a Junk" "Mensaje en Junk"
done

if [ -n "$SERVIDOR2" ]; then
  echo "== Réplica mail1 -> mail2 (persona 4) =="
  ASUNTO=$(id_unico)
  lmtp --from "prueba@$DOMINIO" --to "$A1" --h-Subject "$ASUNTO"
  sleep $((ESPERA * 3))
  buscar_imap "$SERVIDOR2" "$A1" INBOX "$ASUNTO" \
    && pasa "Entregado en $SERVIDOR aparece en $SERVIDOR2" "Mensaje replicado" \
    || falla "Entregado en $SERVIDOR aparece en $SERVIDOR2" "Mensaje replicado"
fi

if [ -n "$MX" ]; then
  echo "== Flujo completo por $MX =="
  ASUNTO=$(id_unico)
  swaks --silent 2 --server "$MX" --tls-optional --from "prueba@$DOMINIO" --to "$A2" \
        --h-Subject "$ASUNTO" --body "Hola, esto es un correo normal de prueba." >/dev/null 2>&1 \
    && sleep "$ESPERA" && buscar_imap "$SERVIDOR" "$A2" INBOX "$ASUNTO" \
    && pasa "Correo legítimo vía MX" "Entregado en INBOX" \
    || falla "Correo legítimo vía MX" "Entregado en INBOX"

  GTUBE='XJS*C4JDBQADN1.NSBN3*2IDNEN*GTUBE-STANDARD-ANTI-UBE-TEST-EMAIL*C.34X'
  if swaks --silent 2 --server "$MX" --tls-optional --from "spam@$DOMINIO" --to "$A1" \
           --h-Subject "Prueba GTUBE" --body "$GTUBE" >/dev/null 2>&1; then
    info "GTUBE vía MX" "Rechazado (5xx) por Rspamd" "Aceptado: Rspamd aún no enganchado o no rechaza GTUBE (anotar)"
  else
    pasa "GTUBE vía MX" "Rechazado (5xx) por Rspamd"
  fi

  if swaks --silent 2 --server "$MX" --tls-optional --from "prueba@$DOMINIO" \
           --to "noexiste@$DOMINIO" --h-Subject "noexiste" >/dev/null 2>&1; then
    info "Usuario inexistente vía MX" "Rechazo en el MX" "Aceptado y luego rebote (backscatter): proponer relay_recipient_maps a la persona 2"
  else
    pasa "Usuario inexistente vía MX" "Rechazo en el MX"
  fi
fi

{
  echo
  echo "**Resultado:** $OK correctas, $FALLOS fallidas."
} >> "$INFORME"
echo
echo "Resultado: $OK correctas, $FALLOS fallidas. Informe en $INFORME"
[ "$FALLOS" -eq 0 ]
