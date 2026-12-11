# Pruebas de caida de un nodo – 10/12/2026 22:16

mx1 `192.168.211.3` · mx2 `192.168.211.4` · mail1 `192.168.211.5` · mail2 `192.168.211.6` · cuenta `usuario@cimsi.lab`

| Orden | Caida provocada | Que se hizo | Esperado | Resultado | Tiempo |
|---|---|---|---|---|---|
| 1 | MX principal (mx1) | stop postfix en mx1; swaks a mx2 | Entra por mx2 y llega al buzon | ✅ OK | 3 s |
| 2 | Backend (mail1) | stop dovecot en mail1; swaks a mx1 | Postfix usa la otra IP de backend y entrega en mail2 | ✅ OK | 3 s |
| 3 | IMAP con un nodo caido | mail1 parado; login IMAPS en mx1:993 | HAProxy marca mail1 DOWN y conecta a mail2 | ✅ OK | 8 s |
| 4 | Recuperacion y replica | start dovecot en mail1; buscar el correo de la prueba 2 | El correo recibido en mail2 aparece en mail1 | ✅ OK | 9 s |
| 5 | Balanceador (HAProxy en mx1) | stop haproxy en mx1; IMAPS a imap.cimsi.lab | El cliente usa la otra IP de imap (mx2) | ❌ FALLO: imap solo resuelve a '192.168.211.5' (falta imap -> mx1 y mx2 en el DNS) | 0 s |
| 6 | Doble fallo (mx1 y mail1) | stop postfix+haproxy en mx1 y dovecot en mail1; enviar por mx2 y leer por mx2:993 | Funciona por mx2, mail2 y HAProxy de mx2 | ✅ OK | 3 s |

**Resultado:** 5 correctas, 1 fallidas.

Estado final de la replica:

```
username          priority fast sync full sync success sync failed next sync secs
usuario@cimsi.lab none     00:00:03  00:19:10  00:19:10     -      00:40:50     
ana@cimsi.lab     none     00:19:10  00:19:10  00:19:10     -      00:40:50     
luis@cimsi.lab    none     00:19:10  00:19:10  00:19:10     -      00:40:50     
```
