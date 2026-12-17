# Inspección de Buceo y Embarcación

> **Para qué es:** Ficha del módulo Inspección de Buceo y Embarcación: qué hace hoy, reglas de negocio, tablas, pantallas y pendientes.

> Clave: `INSPECCION` · Estado: en producción · Última revisión: 2026-12-17
> Empresas con el módulo (2026-10-22): AquaChile, JF Innova, Servimaf.

## Qué hace

Es el módulo original de la app. El prevencionista inspecciona una **faena de
buceo** o una **embarcación** de un contratista en un centro de cultivo,
responde el checklist (Cumple / No cumple / No aplica), registra la cuadrilla,
verificaciones críticas y fotos, y genera el **informe técnico PDF** con número
de informe oficial. Los "No cumple" alimentan el módulo de [Tickets](tickets.md).

## Reglas de negocio

- **Configuración inicial**: área y centro siempre obligatorios. Se indica si el
  puerto está **ABIERTO** o **CERRADO**.
  - Puerto abierto, o cerrado con actividad `PRE_INSPECCION` → inspección completa:
    exige tipo (`INSPECCION_BUCEO` / `INSPECCION_EMBARCACION`) y contratista.
  - **Embarcación** (desde 2026-11-24, decisión del usuario): el selector muestra **solo** las embarcaciones del
    servicio contratista elegido (`getEmbarcaciones`); al cambiar el servicio se borra la embarcación elegida.
    Entre 2026-11-17 y 2026-11-24 mostraba todas ("nombre · servicio") para evitar duplicados cuando una
    embarcación rota de servicio; ese selector sigue en AST. Riesgo conocido: si la embarcación está asignada a
    otro servicio, no aparece y hay que reasignarla en Administración (no crearla de nuevo).
  - Puerto cerrado con otra actividad → se registra solo como **BITACORA**. Desde 2026-12-08 las actividades con
    puerto cerrado son solo **Pre inspección**, **Sin actividad** y **Otras labores** (se quitaron Charlas de
    seguridad y Limpieza de playa).
  - **Puerto cerrado** (2026-12-08): la faena no se habilita ni se suspende; queda **NO APLICA** (`estado_faena`), también
    en pre zarpe. Los resultados de pauta y de Searov embarcación no cambian. Solo cuenta `puerto_abierto = 0`
    explícito (los borradores anteriores al arreglo lo tienen vacío y se tratan como abierto).
- **Tipo de informe** (2026-12-08): Inicial, Consecutiva o **Pre zarpe** (solo formato estándar). Pre zarpe va
  **sin centro** (si se había elegido, se quita), guarda el área en `actividades.area_id` (el área y el cliente del PDF
  salen de ahí) y el servicio queda siempre habilitado: se guarda `estado_faena = HABILITADA` y se muestra
  "Servicio Habilitado". En buceo no se puede forzar suspensión. Historial local: chip PRE ZARPE; historial en
  línea: igual (`supabase_migration_historial_pre_zarpe_v1.sql` aplicada). Tickets e Historial filtran por tipo de informe y por pauta. El dashboard aún no lo distingue.
- **Buceo**: exige al menos **1 participante** en la cuadrilla para finalizar
  (confirmado 2026-10-22). Registra nivel de buceo (`Superficie, Basico,
  Intermedio, Avanzado`), profundidad máxima, compresores y supervisor.
- **Faena habilitada**: lo está si el estado manual es "APROBADO" o si se cumplen
  todos los checks críticos (autorización autoridad marítima, inducción del
  centro, permiso de buceo del centro, plan de contingencias, exámenes
  ocupacionales vigentes). Hay fotos obligatorias de buceo por "slot".
- **NC** exige observación; se registra criticidad (`Tolerable / Moderado / Intolerable`).
- **Pautas de embarcación Seguridad y Habitabilidad** (2026-12-08): tipos "Embarcación · Seguridad" y
  "Embarcación · Habitabilidad" (`formato_informe` = `SEGURIDAD` / `HABITABILIDAD`, mismo `tipo_actividad`
  `INSPECCION_EMBARCACION` y misma numeración: el correlativo de embarcación es uno solo por empresa para Original,
  Seguridad, Habitabilidad, Searov y pre zarpe, y sigue desde el último número de embarcación; verificado en el trigger
  `asignar_numero_informe` 2026-12-08). Generan tickets automáticos igual que la Original. La criticidad de cada pregunta viene fija del Excel del cliente
  (`Tolerable`, `Moderado`, `Importante`, `Intolerable`): se muestra con candado al marcar No cumple y no se edita.
  Resultado ponderado (pesos 1-2-3-4, umbral 80 %): **Cumple conforme**, **Cumple con observaciones** (algún NC no
  tolerable) o **No cumple** (algún Intolerable o menos de 80 %); se guarda en `estado_faena` y sale en el PDF como
  "RESULTADO". Las No aplica no cuentan; si todo es No aplica no se puede finalizar. Sin verificaciones críticas
  de Searov ni potencialidad. Detalle y ejemplos:
  [PESOS_Y_RESULTADO](../planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md).
- **Número de informe**: lo asigna Supabase al pasar a `En Seguimiento`, con
  numeración propia por empresa y por tipo (buceo / embarcación) desde 2026-10-29;
  un número no se reutiliza ([decisión](../decisiones/numeracion-por-empresa.md)). Sin número no hay PDF:
  si se finaliza offline, el PDF se genera en el siguiente sync.
- El diseño del PDF (buceo o embarcación) depende del texto `tipoFaena`, que
  siempre sale de `InspectionReportData.tipoFaenaDe()`. Entre 2026-03-31 y
  2026-10-28 el PDF diferido de embarcación salía con el diseño de buceo y sin
  la dotación (patrón, maquinista, tripulantes).
- **Informe de seguimiento**: una actividad puede referir a otra
  (`actividad_origen_id`) como seguimiento/consecutiva.
- Las inspecciones finalizadas **con embarcación** generan hallazgos y tickets
  automáticos (desde el corte 2026-08-31).
- **Subsanar tickets en la inspección** (2026-12-17): si la pregunta tiene un ticket abierto en la misma embarcación
  y tipo, la tarjeta muestra "Ticket abierto · TCK-… · desde …" (también offline: caché `inspeccion_nc_abiertos`
  que baja el sync). Al marcar **Cumple** avisa que para subsanarlo hace falta una foto de la pregunta; con foto y
  "Subsanar el ticket" encendido, la respuesta guarda `subsana_ticket_id` y al sincronizar el ticket queda
  subsanado y en revisión. La foto no es obligatoria para responder. Al marcar **No cumple** avisa que se suma al
  mismo ticket. Ver [Tickets](tickets.md) y la [decisión](../decisiones/tickets-subsanar-en-inspeccion.md).
- **Fotos con observación que se repiten** (2026-11-29): en cada foto con observación, "¿Es una observación
  pendiente? Vincular (N)" muestra las observaciones abiertas de inspecciones anteriores de la misma embarcación y
  tipo (también offline: caché del sync + inspecciones propias sin ticket de los últimos 45 días). Si escribe algo
  muy parecido sin vincular, aparece la anterior con "Si es la misma observación, debes vincularla" y Vincular /
  No es la misma. Ver [Tickets](tickets.md).
- **Fotos con observación en el % de cumplimiento** (2026-12-15): cada foto con observación lleva una criticidad
  (Tolerable, Moderado, Importante, Intolerable) que elige el auditor; es obligatoria para finalizar. Resta del %
  0,5 / 1 / 1,5 / 2 puntos, con un máximo de 10 entre todas, y si las preguntas daban 80 % o más no lo baja de 80.
  No cambia el resultado de la pauta ni el estado de la faena. Las fotos anteriores (sin criticidad) no restan.
  En el formato Searov no se pide (su PDF no muestra el %).
  Ver [decisión](../decisiones/fotos-observacion-cumplimiento.md).

## Datos

`actividades`, `verificaciones_buceo`, `verificaciones_embarcacion`,
`actividad_participantes`, `inspeccion_respuestas`, `registro_fotografico`,
`formulario_items` (tipos `INSPECCION_BUCEO`: 39 preguntas,
`INSPECCION_EMBARCACION`: 54, `INSPECCION_EMBARCACION_SEGURIDAD`: 34,
`INSPECCION_EMBARCACION_HABITABILIDAD`: 24). Ver [esquema](../base-de-datos/esquema-por-modulo.md#inspección-de-buceo-y-embarcación-inspeccion).

## Pantallas

1. `InspectionSetupScreen` ("Nueva inspección", rehecha 2026-12-08 con `CampoSeleccion`): Puerto → Inspección (tipo y
   tipo de informe) → Ubicación (área, centro) → Servicio (contratista, embarcación). Nombres legibles en
   `lib/features/inspection/domain/tipos_inspeccion.dart`.
2. `InspectionFormScreen`: encabezado según tipo, parámetros de faena, preguntas
   por categoría, verificaciones, fotos y botón Finalizar.

## Archivos principales

- `lib/features/inspection/presentation/controllers/inspection_setup_controller.dart`
- `lib/features/inspection/presentation/controllers/inspection_form_controller.dart`
- `lib/features/inspection/services/pdf_generator_service.dart` (PDF v0.2.5)
- `lib/features/inspection/domain/descuento_fotos.dart` (descuento del % por fotos con observación)
- `lib/features/inspection/services/deferred_pdf_service.dart`
- `lib/features/tickets/data/repositories/ticket_fotos_observacion_repository.dart` (tickets de fotos con observación)

## Pendientes

- Dashboard: pre zarpe, área por `area_id` sin centro, resultados de pauta y criticidad `Importante`
  ([PENDIENTES_DASHBOARD §7](../planificacion/03_por_realizar/PENDIENTES_DASHBOARD.md)).
- Decidir si se corrige `puerto_abierto` en las inspecciones antiguas (quedó `false` por un error del guardado,
  arreglado 2026-12-08).

- Decidir si se regeneran los PDFs de embarcación diferidos emitidos entre
  2026-03-31 y 2026-10-28 (salieron sin dotación).
- Rediseño del informe HTML de buceo: [plan](../planificacion/02_en_progreso/PLAN_REDISENO_INFORME_BUCEO_HTML_V0_2_0.md).
- Criticidad histórica no confiable antes de 2026-03-29: [backlog](../planificacion/03_por_realizar/CRITICIDAD_BACKLOG.md).