# Material para la memoria: capítulo 7, Alta disponibilidad (Persona 4)

## 1. Qué hace esta parte y por qué

El servicio tiene que seguir funcionando aunque caiga una máquina. La alta disponibilidad se
consigue en tres capas, cada una con su propio mecanismo:

| Capa | Mecanismo | Rol |
|---|---|---|
| Entrada de correo (SMTP) | Dos registros MX: mx1 con prioridad 10 y mx2 con prioridad 20. Si mx1 no responde, el emisor usa mx2 | `dns` y `postfix` (P2) |
| Entrega a los buzones | Postfix entrega por LMTP a `backend.cimsi.lab`, que tiene dos registros A (mail1 y mail2). Si uno no responde, prueba el otro | `postfix` (P2) |
| Buzones y acceso del usuario | Réplica de buzones entre mail1 y mail2 (Dovecot dsync) y HAProxy en mx1 y mx2 repartiendo IMAPS y POP3S | `dovecot_replication` y `haproxy` (P4) |

## 2. Réplica de buzones (rol `dovecot_replication`)

Dovecot incluye un replicador: cada cambio en un buzón (mensaje nuevo, borrado, marcado como leído)
genera una notificación (plugin `notify`) y el replicador (plugin `replication`) lo envía al otro nodo
con `dsync` por TCP en el puerto 12345 (servicio `doveadm`), autenticándose con una contraseña compartida.

- **Doble sentido y ambos activos**: mail1 replica con mail2 y mail2 con mail1. Los dos aceptan
  entregas por LMTP y conexiones IMAP/POP3 a la vez.
- **Asíncrona**: el cambio se copia en segundo plano, normalmente en pocos segundos. Cada hora se hace
  además una sincronización completa (`replication_full_sync_interval`).
- **Sin tocar el rol de P3**: el rol solo escribe `/etc/dovecot/extra.d/replication.conf`, que el
  `dovecot.conf` de P3 carga con `!include_try` antes de los bloques `protocol`. Se usa
  `mail_plugins = $mail_plugins notify replication` para no borrar el plugin `sieve` de P3.
- **Requisitos que cumple P3**: `userdb` de tipo `passwd-file` (el replicador necesita listar los
  usuarios) y el usuario `vmail` con el mismo uid/gid 5000 en los dos nodos.
- El nodo par se calcula solo a partir del inventario (el otro miembro del grupo `mail`) y se usa su IP,
  para que la réplica no dependa del DNS.

Ficheros: `roles/dovecot_replication/templates/replication.conf.j2`, `inventory/group_vars/mail.yml`
(`dovecot_replica_password`, `dovecot_doveadm_port`).

## 3. Balanceador (rol `haproxy`)

HAProxy se instala en mx1 y mx2 (solo hay 5 máquinas) y escucha en 993 (IMAPS) y 995 (POP3S). Reparte
las conexiones entre mail1 y mail2 y deja de enviar tráfico al que no responde.

- **Modo TCP**: no descifra nada; el certificado lo presenta Dovecot. Los certificados de mail1 y mail2
  incluyen `DNS:imap.cimsi.lab`, así que el cliente lo verifica aunque se conecte a través de HAProxy.
- **`balance source`**: la misma IP de cliente va siempre al mismo nodo. Reduce las incoherencias
  mientras la réplica, que es asíncrona, se pone al día.
- **Comprobación de salud** cada 3 s: tras 2 fallos el nodo sale del reparto y tras 2 aciertos vuelve.
- **DNS**: `imap.cimsi.lab` resuelve a mx1 y mx2. Si cae el HAProxy de un MX, el cliente usa la otra IP.
- El SMTP (25) no pasa por HAProxy: ya se reparte con los registros MX.
- Página de estadísticas solo en local (`127.0.0.1:8404/stats`).

Ficheros: `roles/haproxy/templates/haproxy.cfg.j2`, `playbooks/persona4.yml`.

## 4. Decisiones y alternativas descartadas

| Decisión | Alternativa descartada | Motivo |
|---|---|---|
| Réplica dsync de Dovecot | Almacenamiento compartido (NFS, GlusterFS) | El almacenamiento compartido sería un único punto de fallo o exigiría otra capa; dsync viene con Dovecot |
| Activo-activo en mail1 y mail2 | Activo-pasivo | Aprovecha los dos nodos y no hace falta conmutar a mano |
| HAProxy en los MX | Una VM más para el balanceador | Solo hay 5 VMs disponibles |
| Modo TCP | Terminar TLS en HAProxy | No hay que duplicar certificados y el cifrado llega hasta Dovecot |
| `balance source` | `roundrobin` | Con réplica asíncrona, cambiar de nodo en cada conexión podría enseñar un buzón aún sin actualizar |

## 5. Pruebas

Script: `scripts/pruebas_caida.sh` (desde nodo5). Genera `docs/pruebas-caida.md` con el resultado y el
tiempo de cada prueba, y al terminar vuelve a arrancar todo lo que ha parado.

| # | Caída provocada | Resultado esperado |
|---|---|---|
| 1 | Postfix en mx1 | El correo entra por mx2 y llega al buzón |
| 2 | Dovecot en mail1 | Postfix prueba la otra IP de backend y entrega en mail2 |
| 3 | Vuelve mail1 | El correo recibido en mail2 aparece también en mail1 |
| 4 | IMAP con mail1 caído | HAProxy marca mail1 como DOWN y conecta con mail2 |
| 5 | HAProxy en mx1 | El cliente usa la otra IP de imap (mx2) |
| 6 | mx1 y mail1 a la vez | Todo sigue funcionando por mx2, mail2 y el HAProxy de mx2 |

Comprobaciones manuales útiles:

```bash
sudo ss -lntp | grep 12345                     # doveadm escuchando (mail1/mail2)
sudo doveadm replicator status '*'             # usuarios y fecha de la última sincronización
sudo doveadm replicator replicate -f '*'       # forzar réplica completa
sudo haproxy -c -f /etc/haproxy/haproxy.cfg    # configuración válida (mx1/mx2)
curl -s 'http://127.0.0.1:8404/stats;csv' | cut -d, -f1,2,18   # estado UP/DOWN de cada nodo
```

## 6. Capacidad de escalar el servicio (apartado propio de la memoria)

El diseño escala horizontalmente añadiendo máquinas al inventario, sin reescribir los roles:

- **Más MX**: basta con añadir una línea `mx3 IP mx` a `instances.txt` y ejecutar `./deploy.sh inv` y
  `./deploy.sh run`. El DNS publica el nuevo registro MX, Postfix y HAProxy se instalan solos y la
  plantilla de HAProxy ya recorre todos los nodos del grupo `mail`.
- **Más nodos de buzones**: HAProxy y el registro `backend` se generan con un bucle sobre `groups['mail']`,
  así que un `mail3` entra automáticamente en el reparto de IMAP/POP3 y de la entrega LMTP.
  Límite actual: la réplica de Dovecot es entre **parejas** de nodos (cada nodo tiene un `mail_replica`).
  Para más de dos nodos habría que repartir los usuarios por parejas (mail1+mail2, mail3+mail4) con
  Dovecot director o proxy, o pasar a almacenamiento compartido/objeto.
- **Escalado vertical**: más CPU y memoria en Proxmox sin cambiar nada de Ansible.
- **Medir antes de escalar**: la monitorización de la Persona 5 (CPU, memoria, cola de Postfix) indica cuándo
  hace falta añadir nodos.

## 7. Limitaciones y mejoras

- **Réplica asíncrona**: si un nodo cae justo después de recibir un mensaje y antes de replicarlo, ese
  mensaje no estará en el otro nodo hasta que el primero vuelva. No se pierde, pero tarda en verse.
- **Sin IP virtual flotante** delante de HAProxy: la alta disponibilidad del cliente depende de que use
  los dos registros A de `imap`. Mejora: Keepalived (VRRP) con una VIP compartida entre mx1 y mx2.
- La **contraseña de réplica** está en claro en `group_vars/mail.yml` (laboratorio). En producción iría
  cifrada con `ansible-vault`.
- El puerto 12345 viaja **sin TLS** por la red interna. Mejora: `doveadm` sobre TLS o limitar el puerto con
  cortafuegos a las IPs de mail1 y mail2.
- Con solo dos nodos de buzones, si caen los dos a la vez no hay servicio de lectura (el correo
  entrante se queda en la cola de Postfix y se entrega cuando vuelven).

## 8. Diapositiva 8 (para P3)

**Alta disponibilidad**: dos MX (prioridad 10/20), `backend` con dos IPs, réplica dsync activo-activo
entre mail1 y mail2, HAProxy en los dos MX para IMAPS/POP3S. Resultado de las 6 pruebas de caída en
`docs/pruebas-caida.md`.
