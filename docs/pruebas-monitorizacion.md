# Pruebas de monitorización y alertas

## Proyecto CIMSI - Persona 5

Fecha: 12/12/2026

Responsable: Persona 5

## 1. Objetivo

Verificar el funcionamiento del sistema de monitorización
desplegado mediante Prometheus, Blackbox Exporter y Grafana,
así como su capacidad para detectar y resolver incidencias.

## 2. Infraestructura monitorizada

| Máquina | IP | Función |
|---|---|---|
| mx1 | 192.168.211.3 | Servidor MX principal |
| mx2 | 192.168.211.4 | Servidor MX secundario |
| mail1 | 192.168.211.5 | Servidor de buzones |
| mail2 | 192.168.211.6 | Servidor de buzones |
| monitor | 192.168.211.7 | Monitorización y control |

## 3. Resultados de monitorización

| Comprobación | Resultado |
|---|---|
| Node Exporter | 5/5 operativos |
| Postfix Exporter | 2/2 operativos |
| Objetivos de Prometheus | 19/19 operativos |
| Sondas Blackbox | 10/10 satisfactorias |
| Reglas de alerta | 8 reglas válidas |
| Grafana | Operativo |
| Dashboard Node Exporter Full | Importado |
| Conexión Grafana-Prometheus | Correcta |
| Smoke Test | 46/46 satisfactorias |

## 4. Consumo de recursos

Medición realizada durante las pruebas del sistema.

| Máquina | CPU | RAM | Disco |
|---|---|---|---|
| mx1 | 1,10 % | 17,68 % | 13,64 % |
| mx2 | 1,00 % | 16,56 % | 14,53 % |
| mail1 | 0,90 % | 11,74 % | 14,17 % |
| mail2 | 1,07 % | 11,85 % | 14,16 % |
| monitor | 17,77 % | 25,08 % | 32,44 % |

## 5. Prueba de activación de alertas

Se realizó una interrupción controlada del servicio
prometheus-node-exporter en mx1 para comprobar la capacidad
de Prometheus de detectar la pérdida de métricas.

La prueba se diseñó para mantener operativos los servicios
de correo durante la interrupción del exportador.

Se configuró una recogida de métricas cada 15 segundos
y una condición de alerta de un minuto de duración.

### Resultados obtenidos

| Hora | Estado | Descripción |
|---|---|---|
| 00:26:49 | Inactive | Estado inicial |
| 00:27:09 | Pending | Incidencia detectada en mx1 |
| 00:28:09 | Firing | Activación de la alerta |
| 00:29:50 | Inactive | Recuperación detectada |
| 00:30:00 | Inactive | Alerta resuelta |

### Evaluación

La alerta se activó 60 segundos después de observarse
el estado Pending, coincidiendo con el umbral establecido
en la configuración de Prometheus.

Una vez recuperada la disponibilidad del exportador,
Prometheus resolvió automáticamente la alerta.

La prueba valida la detección de pérdida de métricas
y el ciclo de activación y resolución de alertas.

## 6. Verificación automática del despliegue

Se desarrolló el script scripts/smoke_test.sh para
comprobar automáticamente los principales componentes
de la infraestructura.

Se obtuvieron los siguientes resultados:

- Comprobaciones realizadas: 46.
- Comprobaciones satisfactorias: 46.
- Comprobaciones fallidas: 0.
- Porcentaje de éxito: 100 %.

## 7. Evidencias

- docs/prueba-alerta-nodocaido.txt
- docs/smoke_20261212_0017.txt

## 8. Conclusiones

Los resultados obtenidos permiten confirmar el correcto
funcionamiento de los componentes evaluados del sistema
de monitorización y su capacidad para detectar incidencias
en la disponibilidad de los exportadores.
