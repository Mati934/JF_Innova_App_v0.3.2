# Embarcaciones (pautas nuevas + pre zarpe)

> **Para qué es:** Carpeta única con todo lo del trabajo nuevo de embarcaciones: lo pedido, lo que existe hoy,
> la propuesta de cómo armarlo, las preguntas abiertas y las pautas (listas de chequeo) que manden.

Estado (2026-12-08): **todo hecho en código y en Supabase**: pre zarpe, pantalla nueva de configuración y pautas
Seguridad y Habitabilidad (58 preguntas cargadas, criticidad `Importante` en el enum). Falta aplicar la migración del
historial en línea y los ajustes del dashboard (abajo). Se deja de lado por ahora el Programa de trabajo ([carpeta cronograma](../cronograma/README.md)).

## Qué se va a hacer (Mati, 2026-12-08)

1. **Pre zarpe** (hecho en código): tercera opción del tipo de informe, junto a Inicial y Consecutiva, en buceo y
   embarcación. Va **sin centro** (si ya se había elegido, se quita) y el servicio queda siempre
   **"Servicio Habilitado"**. Se guarda en `actividades.es_pre_zarpe`; el área se guarda en `actividades.area_id`.
2. **Un solo módulo** (el actual, `INSPECCION`) con nombres legibles: "Inspección de buceo" y tres de embarcación:
   **Embarcación · Original** (la de hoy), **· Seguridad** y **· Habitabilidad** (las dos hojas "Lista de chequeo" del
   Excel). Mismo formato de PDF que embarcación.
3. **Criticidad fija** por pregunta (no se modifica; aparece al marcar No cumple) y **pesos** definidos por nosotros:
   [PESOS_Y_RESULTADO.md](PESOS_Y_RESULTADO.md).
4. Pantalla de configuración ("Nueva inspección") rehecha con el estilo de Turno ([guía](../../../ACTUALIZAR_INTERFAZ.md)).

## Archivos

| Archivo | Qué tiene |
|---|---|
| [REQUISITOS.md](REQUISITOS.md) | Todo lo pedido sobre embarcaciones, con su origen (reuniones, correos del tío, Mati). |
| [ESTADO_ACTUAL.md](ESTADO_ACTUAL.md) | Qué hace hoy la inspección de embarcación (código, tablas, PDF, tickets, dashboard) y qué hay que conservar. |
| [PROPUESTA.md](PROPUESTA.md) | Cómo armarlo: módulo nuevo vs. motor de checklists, una o dos tarjetas, pre zarpe, datos. Borrador para discutir. |
| [PESOS_Y_RESULTADO.md](PESOS_Y_RESULTADO.md) | **Para el tío**: cómo se calcula el % y el resultado, con ejemplos de cada caso. |
| [pautas/ANALISIS_CHEQUEO_AC.md](pautas/ANALISIS_CHEQUEO_AC.md) | Qué trae el Excel de las pautas y qué revisar. |
| [PREGUNTAS.md](PREGUNTAS.md) | Lo que falta saber antes de diseñar (pre zarpe, pautas, estado final, criticidad, quién lo usa). |
| [pautas/](pautas/) | **Aquí se dejan las pautas** (Excel, Word, PDF, fotos). Ver [pautas/LEEME.md](pautas/LEEME.md). |

## Decisiones tomadas

| Fecha | Decisión | Origen |
|---|---|---|
| 2026-11-24 | En la inspección actual, el selector muestra solo las embarcaciones del servicio elegido. | Mati |
| 2026-12-04 | Criticidad **escalable**: cada lista define sus niveles (2, 3, 4…) con orden y peso; las de embarcación usan 4 (Tolerable, Moderado, Importante, Intolerable). | Mati |
| 2026-12-04 | Los **pesos** de la ponderación por criticidad los definimos nosotros. | Correo del tío / Mati |
| 2026-12-08 | ~~Módulo nuevo solo de embarcaciones~~ → **un solo módulo** (el actual) con 3 pautas de embarcación. | Mati |
| 2026-12-08 | Pre zarpe = tercer tipo de informe (buceo y embarcación), sin centro, "Servicio Habilitado". | Mati |
| 2026-12-08 | Pre zarpe en columna propia `es_pre_zarpe` (no `numero_seguimiento = 2`: Historial y dashboard leen > 0 como consecutiva). | Claude, aprobado por Mati ([decisión](../../../decisiones/pre-zarpe-columna-propia.md)) |
| 2026-12-08 | Criticidad fija, visible al marcar No cumple; pesos los definimos nosotros (propuesta 1-2-3-4). | Mati |
| 2026-12-08 | Pesos 1-2-3-4, "Importante" se trata como Moderado (no bloquea), umbral 80 % en las dos pautas, Importante ↔ Alto en tickets, todo No aplica no se puede finalizar. | Claude, aprobado por Mati ("si funciona, está todo aprobado") |
| 2026-12-08 | Duplicados y categorías del Excel se dejan tal cual ("nosotros solo damos la herramienta"); solo se corrige ortografía y "Adm" → "Administrativo". | Mati |
| 2026-12-08 | Las pautas son formatos del mismo tipo `INSPECCION_EMBARCACION` (`formato_informe` = `SEGURIDAD` / `HABITABILIDAD`) y comparten la numeración de embarcación. | Claude, aprobado por Mati |

## Pendiente

- Aplicar `supabase_migration_historial_pre_zarpe_v1.sql` (raíz del repo) en el SQL Editor: historial en línea con
  chip PRE ZARPE y nombre de la pauta. La app ya lo lee y funciona igual sin él.
- Dashboard (otro repo, anotado en [PENDIENTES_DASHBOARD §7](../../03_por_realizar/PENDIENTES_DASHBOARD.md)): pre zarpe, área por `area_id` sin centro, resultados
  `CUMPLE CONFORME` / `CUMPLE CON OBSERVACIONES` / `NO CUMPLE` y criticidad `Importante` (orden y colores).
- Datos viejos: `puerto_abierto` quedó en `false` en 872 de 905 inspecciones de buceo y 87 de 92 de embarcación por un
  error del guardado (corregido 2026-12-08). Decidir si se corrigen.
