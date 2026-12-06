# Proyecto CIMSI - Servicio de correo en alta disponibilidad

Servicio de correo (Postfix, Dovecot, antispam, DKIM, alta disponibilidad y
monitorizacion) desplegado con Ansible en 5 maquinas virtuales de Concordia (Proxmox).

## Maquinas (red 192.168.211.0/24, puerta de enlace .1)

| Proxmox     | Nombre  | IP             | Funcion                              |
|-------------|---------|----------------|--------------------------------------|
| 616 nodo1   | mx1     | 192.168.211.3  | MX: Postfix, Rspamd, OpenDKIM, HAProxy |
| 617 nodo2   | mx2     | 192.168.211.4  | MX: Postfix, Rspamd, OpenDKIM, HAProxy |
| 618 nodo3   | mail1   | 192.168.211.5  | Buzones: Dovecot (IMAP, POP3, LMTP)  |
| 619 nodo4   | mail2   | 192.168.211.6  | Buzones: Dovecot con replica         |
| 620 nodo5   | monitor | 192.168.211.7  | Nodo de control Ansible, monitorizacion y DNS |

Dominio de correo: **cimsi.lab** (variable `mail_domain`).

## Estructura

- `instances.txt`: lista maestra de maquinas (nombre ip rol). Si cambia una IP, se edita aqui y se ejecuta `./deploy.sh inv`.
- `inventory/hosts.ini`: inventario generado desde instances.txt (no editar a mano).
- `inventory/group_vars/`: variables comunes (`all.yml`) y por grupo (`mx.yml`, `mail.yml`, `monitor.yml`).
- `vars/entorno_proxmox.yml` y `vars/entorno_vagrant.yml`: usuario de conexion de cada entorno.
- `playbooks/personaN.yml`: playbook de cada persona. `site.yml` solo los importa.
- `roles/`: un rol por componente. `roles/common` es la base de las 5 maquinas.

## Como se trabaja (en nodo5)

1. Entrar en nodo5 (consola de Proxmox) y trabajar en la carpeta propia `~/pN-repo`.
2. Rama propia: `feature/personaN-tema`. Nunca push directo a `main`.
3. Probar solo lo propio: `ansible-playbook -e @vars/entorno_proxmox.yml playbooks/personaN.yml`
4. Antes de abrir una pull request: `./deploy.sh syntax` sin errores y segunda ejecucion con `changed=0`.
5. No subir claves privadas ni contrasenas (`files/ca/` esta en .gitignore).

## deploy.sh

    ./deploy.sh deps            # instala colecciones de Ansible
    ./deploy.sh inv             # regenera el inventario
    ./deploy.sh ping            # comprueba conexion con las 5 maquinas
    ./deploy.sh syntax          # valida todos los playbooks
    ./deploy.sh check           # simula sin cambiar nada
    ./deploy.sh run             # despliega (proxmox por defecto)
    ./deploy.sh run vagrant     # despliega en el entorno local
    ./deploy.sh run proxmox --limit mx1   # solo en una maquina

## Rol common (Persona 1)

Paquetes de diagnostico (dig, swaks, tcpdump...), nombre de host y FQDN
(`mx1.cimsi.lab`...), nombres de las 5 maquinas en /etc/hosts, zona horaria
Europe/Madrid y hora sincronizada con chrony. Configura cloud-init para que no
deshaga el nombre ni /etc/hosts al reiniciar. Idempotente: la segunda
ejecucion da changed=0.

## Requisitos de las maquinas reales

Ubuntu, usuario `ubuntu` con sudo, clave publica SSH de nodo5 instalada y la IP
indicada en instances.txt. El acceso SSH es solo por clave (sin contrasena).

## Entorno local (opcional)

`vagrant up` levanta las 5 maquinas con las IP de instances.txt.
Con VirtualBox puede hacer falta `/etc/vbox/networks.conf` con `* 192.168.211.0/24`.
