# Tickets

> **Para qué es:** Ficha del módulo Tickets: qué hace hoy, reglas de negocio, tablas, pantallas y pendientes.

> Clave: `TICKETS` · Estado: en producción · Solo online · Última revisión: 2026-12-17
> Empresas con el módulo (2026-10-22): AquaChile, JF Innova, Servimaf.
> Detalle: [ACTUALIZACION_TICKETS_2026-09-03.md](../planificacion/01_realizados/ACTUALIZACION_TICKETS_2026-09-03.md).

## Qué hace

Seguimiento de **no conformidades** hasta su cierre. Un ticket agrupa las
observaciones a corregir (ítems); alguien lo toma, sube la evidencia de
corrección (subsanación) y un administrador aprueba o rechaza.

## Tipos y origen

- Origen `INSPECCION` (automático), `AST` (automático desde hallazgos AST, 2026-11-29) o `SOLICITUD` (manual).
- Tipo `REVISION_OBSERVACIONES` o `SOLICITUD`.

## Ciclo de vida

```mermaid
stateDiagram-v2
  [*] --> ABIERTO
  ABIERTO --> TOMADO: un usuario lo toma
  TOMADO --> FINALIZADO_PENDIENTE_REVISION: todos los ítems subsanados
  FINALIZADO_PENDIENTE_REVISION --> CERRADO: admin aprueba
  FINALIZADO_PENDIENTE_REVISION --> PARCIAL: admin rechaza con motivo
  PARCIAL --> TOMADO
```

## Reglas de negocio

- **Consultas por lista de ids en lotes**: toda consulta que filtra por una lista de ids que crece con los
  datos (ids de tickets, usuarios, centros) usa `consultarEnLotes` (lotes de 100, en
  `domain/ticket_catalog_filter.dart`). Con ~520 UUID en un solo `inFilter` Supabase responde
  `400 Bad Request` (pasó el 2026-12-05 con 549 tickets).
- **Generación automática** (en el sync) desde inspecciones de buceo/embarcación
  finalizadas **con embarcación**. Sin embarcación no se genera ticket, pero la
  inspección queda para reprocesar si luego se le asigna. Solo inspecciones
  desde el corte **2026-08-31**.
- **Hallazgo único**: el mismo NC (empresa + tipo de inspección + pregunta +
  embarcación) mientras esté abierto reutiliza hallazgo y ticket, y suma una
  ocurrencia. Otra embarcación = otro contexto.
- **Fotos con observación con continuidad** (2026-11-29): si la observación repite una pendiente de una
  inspección anterior (mismo tipo de inspección y embarcación), se suma como ítem al mismo ticket (reabre si
  estaba cerrado) en vez de crear otro. Igual que en AST: el auditor vincula, la app sugiere si escribe algo
  parecido y el sync vincula solo si el texto es casi idéntico. El sync procesa las inspecciones en orden de
  fecha. Desde 2026-11-29 una inspección **sin embarcación** tampoco genera tickets de fotos (antes sí): queda
  pendiente entera hasta que se le asigne embarcación, como los NC. Detalle: [decisión](../decisiones/tickets-fotos-observacion-vinculo.md).
- **Fotos con observación**: la unidad es la observación escrita. Varias fotos con
  la misma observación = un ítem. Fotos generales, anexos, verificaciones y fotos
  de pregunta no generan tickets.
- **Hallazgos AST** (2026-11-29): cada hallazgo de un AST finalizado (desde 2026-08-31, con Tickets habilitado)
  genera un ticket con un ítem `AST_HALLAZGO`. Si el hallazgo **repite** uno pendiente, se suma como
  ocurrencia al mismo ticket (si estaba cerrado, se reabre). El vínculo lo marca el auditor en el AST, la app
  se lo sugiere si escribe algo muy parecido y, si se le olvida, el sync lo vincula solo con título casi
  idéntico del mismo servicio y embarcación. Detalle: [decisión](../decisiones/tickets-ast-vinculo-hallazgo.md).
  Los hallazgos vacíos no generan ticket. El PDF del ticket AST es el del último AST.
- Si la inspección tiene 100% de cumplimiento, se pide confirmación antes de
  generar un ticket manual.
- Cada ítem requiere **foto de subsanación**.
- **Subsanado en inspección** (2026-12-17): si una nueva inspección (misma empresa, tipo, embarcación y pregunta)
  responde Cumple con foto y el auditor deja "Subsanar el ticket" encendido, el sync marca todos los ítems del
  ticket como subsanados (`subsanado_via = 'INSPECCION'`, con la inspección y la respuesta; la foto es la de la
  pregunta), deja el ticket en `FINALIZADO_PENDIENTE_REVISION` (si nadie lo tenía tomado, `tomado_por_id` = auditor; si
  lo tenía un técnico, sigue él) y anota
  `SUBSANADO_EN_INSPECCION` ("Verificado en terreno en el informe N° X: cumple."). El admin aprueba o rechaza como
  siempre. No toca tickets cerrados, eliminados o que ya esperan revisión (estos tampoco bajan a la caché).
  Limitación: si la foto de la pregunta no alcanzó a subir cuando el sync procesa la inspección, ese ticket no se
  subsana (el sync no lo reintenta). Notifica al autor y a quien lo tenía
  tomado. Subsanar o deshacer desde el módulo Tickets vuelve la vía a `TICKET`. Solo NC por pregunta (no fotos con
  observación ni AST). [Decisión](../decisiones/tickets-subsanar-en-inspeccion.md).
- Solo quien tomó el ticket puede finalizarlo, con el botón **Finalizar** y un
  **comentario de cierre obligatorio** (qué se hizo). Desde 2026-11-23 ya no se
  finaliza solo al subsanar el último ítem. El comentario queda en
  `ticket_historial_tomas.comentario` (acción `FINALIZADO`) y se muestra
  arriba en el detalle para quien revisa.
- La tarjeta del listado tiene una **franja de color según el origen** (AST cian, inspección azul,
  solicitud gris) con el N° de informe o AST, y muestra embarcación, servicio (contratista), centro, el texto
  del ítem principal con su foto en miniatura y cuántas veces se detectó el hallazgo.
- Filtros: estado, tipo, origen (buceo, embarcación —todas o por pauta: Original, Seguridad, Habitabilidad—,
  AST; columna `tipo_inspeccion`), **tipo de informe** (Inicial, Consecutiva, Pre zarpe; 2026-12-08), área, centro,
  embarcación, contratista (en Supabase). La pauta y el tipo de informe no están en `tickets`: se filtran por la
  inspección que originó el ticket (join `actividades!inner` por `inspeccion_id`); los tickets de AST y las
  solicitudes no entran en esos filtros y, calculados en la app, **Plazo** (vencido, vence
  en 3 días o menos, al día) y **Responsable** (tomados por mí). Un ticket sin ítems (solicitud)
  se puede finalizar directamente.
- Las pautas Seguridad / Habitabilidad y el pre zarpe generan tickets automáticos igual que la embarcación
  original: comparten `tipo_actividad` (`INSPECCION_EMBARCACION`, o buceo en pre zarpe de buceo). La criticidad
  `Importante` se guarda en el hallazgo (verificado 2026-12-08).
- Eliminar (borrado lógico): el autor o un admin.
- Sin conexión, el módulo muestra un bloqueo (no funciona offline).

## Datos

`nc_hallazgos`, `nc_hallazgo_ocurrencias`, `tickets`, `ticket_items`,
`ticket_item_subsanaciones`, `ticket_historial_tomas`, `ticket_notificaciones`.

## Pantallas

`TicketListScreen` (listado y filtros) → `TicketDetailScreen` (tomar, subsanar,
finalizar, aprobar/rechazar). `TicketGenerarScreen` (desde una inspección) y
`TicketSolicitudFormScreen` (solicitud manual).

## Archivos principales

- `lib/features/tickets/domain/ticket_reglas.dart` (reglas puras)
- `lib/features/tickets/data/repositories/ticket_repository.dart`
- `lib/features/tickets/data/repositories/ticket_ast_repository.dart` (tickets AST)
- `lib/features/sync/services/sync_service.dart` (`_generarTicketsAutomaticosFinalizados`, `_generarTicketsAst`)

## Pendientes

- `supabase_migration_tickets_subsanar_en_inspeccion_v1.sql` **aplicada el 2026-12-17** (verificado: 7 columnas, check del
  historial; 867 ítems y 248 subsanaciones quedaron `TICKET`). El dashboard debe publicarse **antes** que la app:
  ver [encargo](../planificacion/03_por_realizar/ENCARGO_DASHBOARD_SUBSANADO_EN_INSPECCION.md).

- ¿El comentario de cierre debe ser obligatorio? Se hizo obligatorio; pendiente de confirmar con quien lo pidió.

- [ERRORES_PENDIENTES_TICKETS.md](../planificacion/02_en_progreso/ERRORES_PENDIENTES_TICKETS.md).
- Tickets históricos con estructura antigua no se regeneran.
- Tickets AST: `supabase_migration_tickets_ast_v1.sql` y `supabase_fix_tickets_ast_historicos_v1.sql`
  **ejecutados el 2026-11-29** (60 tickets AST con 66 ítems y 6 repeticiones de los hallazgos desde el 31-ago;
  218 AST marcados con `tickets_generados_at`). Los tickets de la carga llevan
  `campos_extra_json.carga = 'BACKFILL_AST_2026_11_29'`. La app publicada antes de esta versión muestra los
  tickets AST como solicitud (no se cae), hasta que se publique la nueva.
- No hay botón para separar una ocurrencia vinculada por error (pendiente si hace falta).
- Fotos con observación con continuidad: implementado en la app (2026-11-29);
  `supabase_migration_tickets_fotos_observacion_v1.sql` **ejecutado el 2026-11-29** (4 columnas en
  `registro_fotografico` e índice único de ítems de foto desde el 2026-11-30). Falta publicar la app. Los tickets duplicados anteriores (ej. 7 de "manual de
  primeros auxilios sin anillar" en JULIETA V) no se fusionan solos: pendiente decidir si se juntan con un script.
- Dashboard (2026-11-29, sin commit): separa los tickets por tipo (Buceo, Embarcación, AST, Solicitud) en la
  tarjeta, el explorador (filtro "Tipo", tabla por tipo, listado con detalle del hallazgo AST y su PDF) y los
  informes semanal, mensual y ejecutivo. Pendientes en el `TASKS.md` del dashboard.
- Alertas por fecha de cierre próxima y vínculo con Cronograma (en plan de Cronograma).