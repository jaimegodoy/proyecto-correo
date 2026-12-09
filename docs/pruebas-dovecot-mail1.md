# Pruebas de Dovecot – 06/12/2026 22:02

Servidor: `192.168.211.5` · dominio: `cimsi.lab`

| # | Caso | Esperado | Resultado |
|---|---|---|---|
| 1 | TLS en 993 (sin verificar CA) | Certificado presentado | ✅ OK |
| 2 | TLS en 995 (sin verificar CA) | Certificado presentado | ✅ OK |
| 3 | Puerto 143 cerrado | Sin conexión (solo 993/995) | ✅ OK |
| 4 | Puerto 110 cerrado | Sin conexión (solo 993/995) | ✅ OK |
| 5 | Auth correcta (usuario@cimsi.lab) | auth succeeded | ✅ OK |
| 6 | Auth incorrecta | auth failed | ✅ OK |
| 7 | Entrega por LMTP y lectura IMAPS | Mensaje en INBOX | ✅ OK |
| 8 | Usuario inexistente por LMTP | Rechazo 550 5.1.1 | ✅ OK |
| 9 | Lectura POP3S | STAT/LIST con 1 o más | ✅ OK |
| 10 | Cabecera 'X-Spam: Yes' va a Junk | Mensaje en Junk | ✅ OK |
| 11 | Cabecera 'X-Spam-Status: Yes, score=15.0' va a Junk | Mensaje en Junk | ✅ OK |

**Resultado:** 11 correctas, 0 fallidas.
