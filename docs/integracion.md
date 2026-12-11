# Integración final (Persona 4)

Estado del repositorio revisado el 09/12/2026 y procedimiento para fusionar las ramas en `main`.

## Estado de cada parte

| Persona | Rama / PR | Estado | Qué revisar antes de fusionar |
|---|---|---|---|
| P1 | `feature/persona1-base` (PR #1) | Fusionada en `main` | — |
| P2 | PR #3, #5 y #6 | Fusionadas en `main` | La PR #6 deja `imap.cimsi.lab` apuntando **solo a mail1**. HAProxy necesita que apunte a **mx1 y mx2** (ver conflicto 1) |
| P3 | `feature/persona3-dovecot` (PR #2) | Abierta | Su `.gitignore` **no tiene `files/ca/`** (ver conflicto 2) |
| P4 | `feature/persona4-ha` | Esta rama (creada desde la de P3) | — |
| P5 | — | Sin subir | Falta la rama de monitorización y `smoke_test.sh` |
| P6 | `feature/persona6-antispam` (PR #4) | Abierta | Cambia `dkim_public_key` en `all.yml`, `postfix_milters` en `mx.yml` y la plantilla de DNS de P2 |
| — | `mejora-infraestructura` | **No fusionar** | Rol `common` distinto (Docker, IPs 192.168.57.x): no forma parte del proyecto |

## Orden de fusión

P1 (ya) → P2 (ya) → **P3 → P4 → P6 → P5**. Es el mismo orden de `site.yml`, que ya está bien en `main`:

1. `persona1.yml` common · 2. `persona2.yml` tls, dns, postfix · 3. `persona3.yml` dovecot ·
4. `persona4.yml` réplica y haproxy · 5. `persona6.yml` rspamd y opendkim · 6. `persona5.yml` monitorización

## Conflictos y avisos detectados

1. **DNS de `imap` (P2 / P6).** En `main`, `roles/dns/templates/dnsmasq-cimsi.conf.j2` tiene
   `address=/imap.cimsi.lab/<IP de mail1>`. La rama de P6 lo cambia a un bucle sobre `groups['mx']`
   (imap → mx1 y mx2), que es lo que necesita HAProxy. Al fusionar P6, **quedarse con la versión del
   bucle sobre mx**. Avisar a P2 (aimatgr), que es el dueño del rol. Los certificados de mail1 y mail2 ya
   llevan `DNS:imap.cimsi.lab` (rol tls de P2), así que el cliente verifica bien aunque pase por HAProxy.
2. **`.gitignore` de P3.** La rama de P3 se creó antes de que `main` añadiera `files/ca/`. Si al fusionar
   git deja la versión de P3, la clave privada de la CA se podría subir. Comprobar después de fusionar:
   `grep -n 'files/ca/' .gitignore`.
3. **`inventory/group_vars/mail.yml`.** Esta rama parte de la de P3: contiene sus `mail_users` y debajo las
   variables de réplica. Fusionar P3 antes que P4 evita el conflicto.
4. **Clave privada DKIM (P6).** `files/dkim/mail.private` está en el repositorio. La guía lo permite en el
   laboratorio, pero hay que citarlo en la memoria como limitación (mejora: `ansible-vault`).
5. **Milters.** Postfix se configura antes de que existan Rspamd y OpenDKIM; como
   `milter_default_action = accept`, no se pierde correo. Tras la primera ejecución completa, ejecutar
   `site.yml` otra vez para que todo quede con los milters activos.

## Comandos (en nodo5, carpeta `~/proyecto-final`)

```bash
git clone <URL_DEL_REPO> ~/proyecto-final && cd ~/proyecto-final
git fetch origin
git merge --no-ff origin/feature/persona3-dovecot   -m "Integra persona 3: dovecot"
grep -n 'files/ca/' .gitignore || echo 'files/ca/' >> .gitignore
git merge --no-ff origin/feature/persona4-ha        -m "Integra persona 4: replica y haproxy"
git merge --no-ff origin/feature/persona6-antispam  -m "Integra persona 6: rspamd y opendkim"
#   conflicto en dnsmasq-cimsi.conf.j2 -> quedarse con imap en el bucle de groups['mx']
git merge --no-ff origin/feature/persona5-monitor   -m "Integra persona 5: monitorizacion"
./deploy.sh syntax
git push origin main
```

Si `main` está protegida, lo mismo se hace aceptando las PR en ese orden desde GitHub.

## Despliegue y verificación

```bash
./deploy.sh ping                # 5 pong
./deploy.sh run                 # primera pasada
./deploy.sh run                 # segunda pasada: changed=0 en todas
bash scripts/pruebas_caida.sh   # 6 pruebas de caída -> docs/pruebas-caida.md
git tag -a v1.0 -m "Version entregable" && git push origin v1.0
```

Después, avisar a P5 para la verificación completa (`smoke_test.sh`) y pasar a P6 `docs/pruebas-caida.md`
y `docs/persona4-memoria.md`.
