# Cronograma / Programa de trabajo

> **Para qué es:** Carpeta única con todo lo del cronograma (programas de trabajo anuales por cliente): requisitos,
> plan vigente, dashboard, el Excel de ejemplo y el plan viejo como histórico.

Estado (2026-12-07): **en desarrollo, sin publicar**. El módulo se llama ahora **Programa de trabajo**: período libre,
tipos de actividad y destinos ([PLAN §0](PLAN.md#0-rediseño-2026-12-07-período-libre-tipos-y-destinos)). Migración aplicada (2026-12-07).
Falta probarlo, la reunión con el tío (2026-12-08) y enviarle el mensaje de columnas.

## Archivos

| Archivo | Qué tiene |
|---|---|
| [TRASPASO_SIGUIENTE_CHAT.md](TRASPASO_SIGUIENTE_CHAT.md) | **Empezar aquí (2026-12-07)**: pedido nuevo de Mati (rango de fechas, formatos distintos por cliente, tipos que redirigen), análisis de los archivos de San Agustín y borrador del mensaje al tío. |
| [MENSAJE_TIO_COLUMNAS_EXCEL.md](MENSAJE_TIO_COLUMNAS_EXCEL.md) | Mensaje para el tío: columnas a agregar al Excel (TIPO, REGISTRO EN APP, período). Revisar con Mati antes de enviar. |
| [excel/PLANTILLA_PROGRAMA_TRABAJO.xlsx](excel/PLANTILLA_PROGRAMA_TRABAJO.xlsx) | Plantilla PGR con las columnas nuevas y listas desplegables. |
| [REQUISITOS.md](REQUISITOS.md) | Lo pedido, con las palabras originales y de dónde sale, y cómo se entiende. |
| [PLAN.md](PLAN.md) | **Plan vigente**: modelo, flujo, carga del Excel, autocompletar, sin conexión, datos, fases. |
| [PREGUNTAS_REUNION.md](PREGUNTAS_REUNION.md) | Preguntas de negocio para el tío (reunión 2026-12-08). |
| [excel/ANALISIS_EXCEL.md](excel/ANALISIS_EXCEL.md) | Qué trae el Excel PGR del tío, problemas y cómo se carga. |
| [DASHBOARD.md](DASHBOARD.md) | Tarjeta y vistas del cronograma en el dashboard web y seguimiento de su avance. |
| [excel/](excel/) | **Aquí se deja el Excel** que manda el tío o el cliente (ver [excel/LEEME.md](excel/LEEME.md)). |
| [demo/](demo/) | Videos demo del módulo (2026-12-10): `trailer.html` (datos de prueba) y `trailer-san-agustin.html` (IPER real de San Agustín, desde cero, explica las 3 formas de cargar). Recreaciones HTML de las pantallas; los `.mp4` se generan aparte y no van a git. |
| [HISTORICO_PLAN_MVP_2026-08.md](HISTORICO_PLAN_MVP_2026-08.md) | Plan viejo (2026-08-13). Solo referencia; lo reemplaza PLAN.md. |

## Decisiones tomadas

| Fecha | Decisión | Origen |
|---|---|---|
| 2026-08-24 | Se genera desde una matriz anual; tareas solo mensuales; % de cumplimiento por empresa y por mes. | Reunión 24-08 |
| 2026-09-24 | Planilla con formato nuestro; "X veces al mes" por tarea; cierre por archivo/imagen (un botón) o redirigiendo al módulo; responsables más adelante. (El "formato nuestro" se reemplazó el 2026-12-07 por el PGR del tío.) | Reunión 24-09 |
| 2026-12-07 | Las tareas son de un **cliente** al que el tío le ofrece el programa, y las ven y ejecutan las empresas del sistema con el módulo (hoy solo JF Innova). Cliente de ejemplo: "Empresa Benji". | Mati |
| 2026-12-07 | Se carga el **mismo formato PGR** que usa el tío (no uno inventado). | Análisis del Excel |
| 2026-12-07 | Rol admin crea y edita; módulo activo cumple. Por defecto se ven todos los programas activos; restricción opcional por empresa y por persona (tabla desde el inicio). | Mati (resp. 4) |
| 2026-12-07 | Sin fecha límite dentro del mes; si el mes termina sin cumplir queda **atrasada** y se puede seguir haciendo. | Mati (resp. 5) |
| 2026-12-07 | Primero se crea el cronograma; después se carga el Excel; luego las tareas se pueden crear y editar a mano. | Mati |
| 2026-12-07 | Si el cliente existe en `empresas`, se vincula a ella. | Mati (resp. 2) |
| 2026-12-07 | Cada cumplimiento queda en una tabla propia que apunta al registro del módulo (no se deduce por empresa). | Mati (resp. 1) |
| 2026-12-07 | Al crear una tarea que abre un módulo se puede configurar qué campos autocompletar. | Mati (resp. 1) |
| 2026-12-07 | El Excel se carga **desde el módulo Cronograma en la app (solo admin)** y también desde el dashboard. | Mati (resp. 3) |
| 2026-12-07 | Admin y carga con internet; las tareas que abren un módulo se pueden avanzar sin conexión (ver PLAN §6). | Recomendación aceptada (resp. 4) |
| 2026-12-07 | % de cumplimiento en la app (pantalla estilo Tickets) y en el dashboard (más completo). | Mati (resp. 5) |
| 2026-12-07 | **Período libre** (hoy → +1 año, editable), **tipo de actividad** separado del **destino**, un solo cierre genérico, sin autocompletar configurable, Excel matriz o filas con TIPO y REGISTRO EN APP. Reemplaza el año y el autocompletar de arriba. | Mati + análisis (PLAN §0) |
| 2026-12-07 | **Cierre general "Evidencia"**: foto o archivo + comentario, para las actividades sin módulo en la app. Va dentro del cronograma, no como tarjeta aparte. | Mati |

## Módulo en la app (2026-12-07)

El prototipo en memoria se reemplazó por el módulo real (código en `lib/features/cronograma/programas/`, datos en
Supabase). Qué hace y sus reglas: [ficha del módulo](../../../modulos/cronograma.md).

`supabase_migration_cronograma_programas_v1.sql` quedó aplicado el 2026-12-07. **No publicar** hasta que Mati lo indique: las empresas con el módulo habilitado lo verían.

Con el período libre, un programa creado hoy parte limpio (hoy → +1 año). Un Excel con período pasado mostrará
meses vencidos salvo que se cargue también lo realizado (pregunta #24).

## Abierto

Ver [PREGUNTAS_REUNION.md](PREGUNTAS_REUNION.md) y [PLAN.md §10](PLAN.md#10-preguntas-abiertas).

## Lo que existe hoy

Ficha del módulo actual: [docs/modulos/cronograma.md](../../../modulos/cronograma.md). Hay código (unas 2.800 líneas)
y 15 tablas `cronograma_*`, pero **no hay datos reales** (al 2026-12-07: 1 cliente "Prueba", 0 tareas programadas)
y no carga Excel. El plan nuevo lo simplifica (PLAN §8).
