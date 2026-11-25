
# Proyecto de Correo - CIMSI

## 1. Descripción

Proyecto grupal de la asignatura Configuración,
Implementación y Mantenimiento de Sistemas Informáticos
(CIMSI).

El objetivo es desplegar una infraestructura de correo
electrónico automatizada mediante Vagrant, Ansible y Docker,
incluyendo servicios SMTP, IMAP, antispam, alta
disponibilidad y monitorización.

## 2. Arquitectura

La infraestructura local está formada por cinco máquinas
virtuales Ubuntu 24.04.

| Máquina | IP | Función |
|---|---|---|
| mx1 | 192.168.57.21 | Servidor MX principal |
| mx2 | 192.168.57.22 | Servidor MX secundario |
| mail1 | 192.168.57.23 | Servidor de buzones |
| mail2 | 192.168.57.24 | Segundo servidor de buzones |
| monitor | 192.168.57.25 | Monitorización |

Las máquinas se conectan mediante una red privada
de VirtualBox.

La asignación definitiva de servicios se confirmará
durante la integración del equipo.

## 3. Herramientas utilizadas

- Vagrant: creación automatizada de máquinas virtuales.
- VirtualBox: proveedor local de virtualización.
- Ansible: automatización de configuración.
- Docker: ejecución de contenedores.
- Git y GitHub: control de versiones y colaboración.
- Proxmox VE: plataforma prevista para infraestructura.
- Ubuntu Server: sistema operativo de los servidores.

## 4. Estructura del repositorio

proyecto-correo/
    Vagrantfile
    instances.txt
    ansible.cfg
    deploy.sh
    site.yml
    site-full.yml
    README.md
    roles/
        common/
        postfix/
        dovecot/
        antispam/
        alta_disponibilidad/
        monitorizacion/
    docs/
    scripts/

## 5. Preparación

Requisitos del laboratorio local:

- Linux con Vagrant instalado.
- VirtualBox operativo.
- Ansible instalado en el equipo de control.
- Virtualización disponible.
- Espacio suficiente para las cinco máquinas.

Clonar el repositorio:

    git clone https://github.com/jaimegodoy/proyecto-correo.git

Entrar en el proyecto:

    cd proyecto-correo

## 6. Despliegue de infraestructura

Dar permisos de ejecución:

    chmod +x deploy.sh

Desplegar infraestructura base completa:

    ./deploy.sh

Desplegar una máquina:

    ./deploy.sh mx1

Verificar el estado:

    vagrant status

La infraestructura base ejecuta el rol common.

Cuando estén implementados todos los roles:

    ./deploy.sh all full

## 7. Roles de Ansible

### common

Configuración base del sistema:
- Instalación de paquetes básicos.
- Instalación de Docker y Compose.
- Activación del servicio Docker.
- Configuración del usuario vagrant.
- Resolución interna de nombres.

### postfix

Configuración del servicio SMTP.

### dovecot

Configuración del servicio IMAP y buzones.

### antispam

Protección frente a correo no deseado.

### alta_disponibilidad

Mecanismos de redundancia y recuperación.

### monitorizacion

Supervisión y comprobación de servicios.

Los roles de los demás integrantes deben completarse
y verificarse antes del despliegue integral.

## 8. Trabajo colaborativo

Cada integrante debe:

1. Implementar el rol asignado.
2. Incluir todas las tareas y plantillas necesarias.
3. Probar su funcionamiento.
4. Documentar requisitos y dependencias.
5. Subir sus cambios mediante una rama y pull request.

La integración se realizará desde el playbook principal.

## 9. Validación

Validar Vagrant:

    vagrant validate

Comprobar estado de máquinas:

    vagrant status

Validar sintaxis de Ansible:

    ansible-playbook -i instances.txt --syntax-check site.yml

Las pruebas de conectividad y ejecución deben realizarse
sobre máquinas operativas.

## 10. Estado del proyecto

- Infraestructura local: definida, pendiente de verificación.
- Rol common: implementado, pendiente de validación final.
- Resto de roles: pendientes de integración.
- Despliegue completo: pendiente.
- DNS público y dominio: pendiente de confirmación.
- Pruebas conjuntas: pendientes.

## 11. Limitaciones

El despliegue inicial utiliza una red privada de laboratorio.
La configuración de producción necesita validar el acceso
externo, la seguridad, el DNS público y la alta disponibilidad.

## 12. Asignatura

CIMSI - Proyecto grupal de infraestructura de correo.
