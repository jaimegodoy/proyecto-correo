require ["fileinto"];

# Rspamd en modo milter añade por defecto "X-Spam: Yes" a los correos dudosos.
# Si la persona 6 activa la cabecera extendida, la que llega es
# "X-Spam-Status: Yes, score=...". Se aceptan las dos para no depender de eso.
if anyof (header :contains "X-Spam" "Yes",
          header :contains "X-Spam-Status" "Yes") {
  fileinto "Junk";
  stop;
}
