#!/usr/bin/env bash

# ============================================================
# PROYECTO CIMSI - SERVIDOR DE CORREO EN ALTA DISPONIBILIDAD
# Persona 5 - Verificacion automatica del despliegue
# ============================================================

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

DOM="cimsi.lab"
CA="/etc/ssl/mail/ca.crt"
USUARIO="usuario"
FALLOS=0
CORRECTAS=0

ip_of() {
    awk -v nombre="$1" '$1==nombre {print $2; exit}' instances.txt
}

DNS=$(ip_of monitor)

ok() {
    echo "[ OK ] $*"
    CORRECTAS=$((CORRECTAS+1))
}

ko() {
    echo "[FALLO] $*"
    FALLOS=$((FALLOS+1))
}

seccion() {
    echo ""
    echo "=================================================="
    echo "$1"
    echo "=================================================="
}

puerto() {
    local h="$1"
    local p="$2"

    if nc -z -w3 "$(ip_of "$h")" "$p"; then
        ok "$h - Puerto $p disponible"
    else
        ko "$h - Puerto $p no disponible"
    fi
}

registro() {
    local tipo="$1"
    local nombre="$2"
    local esperado="$3"

    if dig +time=3 +tries=1 +short @"$DNS" \
        "$nombre" "$tipo" | grep -F "$esperado" >/dev/null; then
        ok "DNS $tipo $nombre - $esperado"
    else
        ko "DNS $tipo $nombre - falta $esperado"
    fi
}

echo "PROYECTO CIMSI - SMOKE TEST"
echo "Fecha: $(date '+%d/%m/%Y %H:%M:%S')"
echo "Dominio: $DOM"
echo "Nodo de control: $DNS"

# ============================================================
# 1. DNS
# ============================================================

seccion "1. COMPROBACION DNS"

registro MX "$DOM" "mx1.$DOM."
registro MX "$DOM" "mx2.$DOM."

registro A "imap.$DOM" "$(ip_of mx1)"
registro A "imap.$DOM" "$(ip_of mx2)"

registro A "backend.$DOM" "$(ip_of mail1)"
registro A "backend.$DOM" "$(ip_of mail2)"

registro TXT "$DOM" "v=spf1"
registro TXT "_dmarc.$DOM" "v=DMARC1"
registro TXT "mail._domainkey.$DOM" "v=DKIM1"

# ============================================================
# 2. SERVIDORES MX
# ============================================================

seccion "2. SERVIDORES MX"

for h in mx1 mx2; do
    for p in 25 993 995 9100 9154; do
        puerto "$h" "$p"
    done
done

# ============================================================
# 3. SERVIDORES DE BUZONES
# ============================================================

seccion "3. SERVIDORES DOVECOT"

for h in mail1 mail2; do
    for p in 993 995 9100; do
        puerto "$h" "$p"
    done
done

# ============================================================
# 4. MONITORIZACION
# ============================================================

seccion "4. SERVICIOS DE MONITORIZACION"

for p in 53 9090 9100 3000; do
    puerto monitor "$p"
done

if curl -fsS --max-time 5 \
    http://127.0.0.1:9115/metrics >/dev/null; then
    ok "Blackbox Exporter disponible"
else
    ko "Blackbox Exporter no disponible"
fi

if curl -fsS --max-time 5 \
    http://127.0.0.1:9090/-/ready >/dev/null; then
    ok "Prometheus operativo"
else
    ko "Prometheus no disponible"
fi

if curl -fsS --max-time 5 \
    http://127.0.0.1:3000/api/health |
    python3 -c 'import json,sys; sys.exit(json.load(sys.stdin).get("database")!="ok")'; then
    ok "Grafana y base de datos operativos"
else
    ko "Grafana o base de datos no disponibles"
fi

# ============================================================
# 5. CERTIFICADOS TLS
# ============================================================

seccion "5. CERTIFICADOS TLS"

for h in mx1 mx2; do

    if timeout 12 openssl s_client \
        -starttls smtp \
        -connect "$h.$DOM:25" \
        -servername "$h.$DOM" \
        -verify_hostname "$h.$DOM" \
        -verify_return_error \
        -CAfile "$CA" \
        </dev/null >/dev/null 2>&1; then

        ok "Certificado SMTP valido en $h"
    else
        ko "Error TLS SMTP en $h"
    fi
done

for h in mail1 mail2; do

    if timeout 12 openssl s_client \
        -connect "$h.$DOM:993" \
        -servername "$h.$DOM" \
        -verify_hostname "$h.$DOM" \
        -verify_return_error \
        -CAfile "$CA" \
        </dev/null >/dev/null 2>&1; then

        ok "Certificado IMAPS valido en $h"
    else
        ko "Error TLS IMAPS en $h"
    fi
done

# ============================================================
# 6. COMUNICACION LMTP
# ============================================================

seccion "6. COMUNICACION LMTP DESDE LOS MX"

for destino in mail1 mail2; do

    if ansible mx -e @vars/entorno_proxmox.yml \
        -m wait_for \
        -a "host=$(ip_of "$destino") port=24 timeout=5" \
        >/dev/null; then

        ok "LMTP desde ambos MX hacia $destino"
    else
        ko "Error LMTP hacia $destino"
    fi
done

# ============================================================
# 7. SERVICIOS ANTISPAM
# ============================================================

seccion "7. RSPAMD Y OPENDKIM"

for servicio in rspamd opendkim; do

    if ansible mx -e @vars/entorno_proxmox.yml \
        -m command \
        -a "systemctl is-active $servicio" \
        >/dev/null; then

        ok "$servicio activo en ambos MX"
    else
        ko "$servicio con problemas"
    fi
done

# ============================================================
# 8. OBJETIVOS DE PROMETHEUS
# ============================================================

seccion "8. OBJETIVOS DE PROMETHEUS"

if curl -fsS --max-time 8 \
    http://localhost:9090/api/v1/targets |
    python3 -c '
import json,sys
data=json.load(sys.stdin)
targets=data["data"]["activeTargets"]
caidos=[t for t in targets if t["health"]!="up"]
print("Objetivos encontrados:",len(targets))
for t in caidos:
    print("DOWN:",t["labels"].get("instance"))
sys.exit(0 if len(targets)>=19 and not caidos else 1)
'; then

    ok "Prometheus recoge todos los objetivos"
else
    ko "Objetivos de Prometheus incompletos o caidos"
fi

# ============================================================
# 9. BLACKBOX EXPORTER
# ============================================================

seccion "9. DISPONIBILIDAD DE SERVICIOS BLACKBOX"

if curl -fsSG --max-time 8 \
    http://localhost:9090/api/v1/query \
    --data-urlencode 'query=probe_success' |
    python3 -c '
import json,sys
datos=json.load(sys.stdin)["data"]["result"]
fallos=0
for r in datos:
    valor=float(r["value"][1])
    print(r["metric"]["instance"],
          "OK" if valor==1 else "FALLO")
    if valor!=1:
        fallos+=1
sys.exit(0 if len(datos)>=10 and fallos==0 else 1)
'; then

    ok "Sondas de Blackbox correctas"
else
    ko "Sondas Blackbox incompletas o fallidas"
fi

# ============================================================
# 10. ENVIO Y REPLICACION DE CORREO
# ============================================================

seccion "10. ENVIO Y REPLICACION DE CORREO"

ASUNTO="smoke-p5-$(date +%s)-$$"

if timeout 30 swaks \
    --to "$USUARIO@$DOM" \
    --from "prueba@$DOM" \
    --server "mx1.$DOM" \
    --tls --tls-verify \
    --h-Subject "$ASUNTO" \
    --body "Prueba automatica del proyecto CIMSI" \
    >/dev/null 2>&1; then

    ok "Correo aceptado por mx1"

    for h in mail1 mail2; do

        encontrado=0

        for intento in 1 2 3 4 5 6; do

            if ssh -o BatchMode=yes \
                -o ConnectTimeout=5 \
                "ubuntu@$(ip_of "$h")" \
                "sudo -n doveadm search -u '$USUARIO@$DOM' mailbox INBOX HEADER Subject '$ASUNTO'" \
                | grep -q '[^[:space:]]'; then
                encontrado=1
                break
            fi

            sleep 5
        done

        if [ "$encontrado" -eq 1 ]; then
            ok "Mensaje localizado en $h"
        else
            ko "Mensaje no localizado o acceso fallido en $h"
        fi
    done

else
    ko "Error al enviar correo por mx1"
fi

# ============================================================
# 11. PRUEBA ANTISPAM GTUBE
# ============================================================

seccion "11. PRUEBA ANTISPAM GTUBE"

GTUBE='XJS*C4JDBQADN1.NSBN3*2IDNEN*GTUBE-STANDARD-ANTI-UBE-TEST-EMAIL*C.34X'

RESPUESTA=$(timeout 30 swaks \
    --to "$USUARIO@$DOM" \
    --from "spam@$DOM" \
    --server "mx1.$DOM" \
    --tls --tls-verify \
    --h-Subject "Prueba GTUBE CIMSI" \
    --body "$GTUBE" 2>&1)

if echo "$RESPUESTA" |
    grep -Ei '5[0-9]{2}.*(spam|gtube|rspamd)' >/dev/null; then

    ok "GTUBE rechazado por el filtro antispam"
else
    ko "Rechazo GTUBE no confirmado. Revisar respuesta SMTP"
    echo "$RESPUESTA" | tail -8
fi

# ============================================================
# RESULTADO FINAL
# ============================================================

seccion "RESULTADO FINAL"

echo "Comprobaciones correctas: $CORRECTAS"
echo "Comprobaciones fallidas: $FALLOS"
echo "Total: $((CORRECTAS+FALLOS))"

if [ "$FALLOS" -eq 0 ]; then
    echo "RESULTADO: TODO CORRECTO"
else
    echo "RESULTADO: REVISAR INCIDENCIAS"
fi

exit "$FALLOS"
