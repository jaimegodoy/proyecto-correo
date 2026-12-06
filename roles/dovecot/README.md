# Rol dovecot (Persona 3)

Buzones en **mail1** (192.168.211.5) y **mail2** (192.168.211.6): IMAPS 993, POP3S 995 y LMTP 24 (entrega desde Postfix). Los puertos 143 y 110 están cerrados.

| Qué | Dónde |
|---|---|
| Buzones | `/var/mail/vhosts/cimsi.lab/<usuario>/Maildir` (dueño `vmail`, uid/gid 5000) |
| Usuarios | `inventory/group_vars/mail.yml` → `mail_users` (nombre + hash SHA512-CRYPT) → `/etc/dovecot/users` |
| Certificados | `{{ tls_dir }}/<host>.crt` y `.key` de la Persona 2. Si aún no existen, usa el autofirmado de `/etc/dovecot/private/` |
| Spam a Junk | Regla Sieve global `/etc/dovecot/sieve/before.d/spam.sieve` (cabeceras `X-Spam: Yes` o `X-Spam-Status: Yes`) |

## Gancho para otros roles (Persona 4)

`dovecot.conf` incluye `/etc/dovecot/extra.d/*.conf` **antes** de los bloques `protocol`. La réplica (notify, replication, doveadm en el puerto 12345) va en un fichero de ese directorio, por ejemplo `extra.d/replication.conf`, sin tocar este rol. Si define `mail_plugins`, que use siempre `mail_plugins = $mail_plugins notify replication`.

userdb y passdb usan `passwd-file`, así que se pueden listar los usuarios (`doveadm user '*'`), como necesita la réplica.

## Seguridad

LMTP (24) no pide contraseña. El cortafuegos solo debe permitirlo desde mx1 (.3) y mx2 (.4).

## Uso

```bash
ansible-playbook -e @vars/entorno_proxmox.yml playbooks/persona3.yml
./scripts/pruebas_correo.sh                          # desde monitor, contra mail1
SERVIDOR=192.168.211.6 ./scripts/pruebas_correo.sh       # contra mail2
```

Usuarios de prueba: `usuario@cimsi.lab`, `ana@cimsi.lab` y `luis@cimsi.lab`, todos con contraseña `Prueba123`.
