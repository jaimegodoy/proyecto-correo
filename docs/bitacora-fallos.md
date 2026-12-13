# Bitácora de fallos y verificación

Proyecto CIMSI - Servicio de correo en alta disponibilidad

Responsable: Persona 5 - Monitorización y verificación

## Incidencia 1. Verificación de certificados TLS

- Fecha: 11/12/2026
- Componente: Postfix y certificados TLS.
- Máquinas afectadas: mx1 y mx2.
- Estado: Resuelto.

### Problema detectado

Durante las pruebas de envío de correo mediante Swaks se detectó
un error de verificación del nombre del servidor.

Mensaje obtenido:

TLS peer certificate passed CA verification, failed host verification.

### Causa

Las conexiones se realizaban utilizando las direcciones IP de los
servidores, mientras que los certificados estaban emitidos para
los nombres mx1.cimsi.lab y mx2.cimsi.lab.

### Solución

Se sustituyeron las direcciones IP por los nombres de dominio
correspondientes y se repitieron las pruebas mediante Swaks
utilizando la opción --tls-verify.

### Resultado

Ambos servidores superaron la verificación de la autoridad
certificadora y del nombre del servidor, estableciendo conexiones
cifradas mediante TLS 1.3.

No fue necesario modificar los certificados ni su configuración.

