# Esquema por módulo

> **Para qué es:** Qué tablas usa cada módulo, en SQLite y en Supabase, qué guarda cada una y su tamaño aproximado.

> Última revisión: 2026-12-08. Filas = conteo aproximado en Supabase al 2026-10-22.
> Local = tabla espejo en SQLite (normalmente `<tabla>_pendientes`).

## Numeración de informes (todos los módulos)

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `numeradores_informe` | — | Último número por empresa, tipo de informe y año (año 0 si no aplica). Solo lo escriben los triggers. Desde 2026-10-29; ver [decisión](../decisiones/numeracion-por-empresa.md). | 8 |

## Inspección de Buceo y Embarcación (`INSPECCION`)

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `actividades` | `actividades_pendientes` | Cabecera: tipo (`INSPECCION_BUCEO`, `INSPECCION_EMBARCACION`, `BITACORA`), centro, contratista, embarcación, fechas, horas, estado, `numero_informe`, `actividad_origen_id` (seguimiento), `formato_informe` (NULL = estándar, `SEAROV` = [Inspección Searov](../modulos/inspeccion-searov.md), `SEGURIDAD` / `HABITABILIDAD` = pautas de embarcación desde 2026-12-08, check `actividades_formato_informe_check`; desde v63), `inspector_nombre` y `recibe_nombre` (quién realiza y quién recibe, escritos en el formulario Searov; desde v64), `es_pre_zarpe` (informe de pre zarpe, sin centro; desde v71) y `area_id` (área elegida al comenzar; desde v71). En Supabase las crea `supabase_migration_pre_zarpe_v1.sql` (aplicada 2026-12-08). Solo en SQLite: `firma_inspector_path`, `firma_recibe_path` (PNG en el dispositivo, no suben). | 844 |
| `verificaciones_buceo` | `verificaciones_buceo` | 1:1 con actividad. Checks críticos de faena, nivel y profundidad, compresores, supervisor. | 739 |
| `verificaciones_embarcacion` | `verificaciones_embarcacion` | 1:1 con actividad de embarcación. | 70 |
| `actividad_participantes` | `actividad_participantes` | Cuadrilla: personal y rol en la faena. `respuestas_personal` (jsonb, v63): respuestas por buzo de Inspección Searov. | 3170 |
| `inspeccion_respuestas` | `inspeccion_respuestas_pendientes` | Respuesta por pregunta (`C/NC/N/A`), observación, criticidad registrada. `subsana_ticket_id` (2026-12-17): Cumple con foto que subsana ese ticket abierto; local desde v73, en Supabase con `supabase_migration_tickets_subsanar_en_inspeccion_v1.sql` (aplicada 2026-12-17). | 29162 |
| `registro_fotografico` | `fotos_pendientes` | Fotos por pregunta, generales y con observación. Fotos con observación (2026-11-29): `foto_local_id` (id del teléfono), `repite_ticket_id` o `repite_foto_id` + `vinculo_tipo` (observación pendiente que repite). Local además `repite_titulo`, `repite_ref`. `criticidad` (2026-12-15, `Tolerable`/`Moderado`/`Importante`/`Intolerable`, NULL en las anteriores): descuenta del % de cumplimiento; local desde v72, en Supabase con `supabase_migration_fotos_observacion_criticidad_v1.sql` (aplicada 2026-12-15). | 34852 |
| — | `inspeccion_nc_abiertos` (v73) | Caché que baja el sync: tickets de NC por pregunta no cerrados de la empresa (tipo, embarcación, `item_id`, código, desde, ocurrencias), para mostrar "Ticket abierto" y subsanar offline. | — |
| — | `inspeccion_obs_abiertas` (v70) | Caché que baja el sync: tickets de fotos con observación de la empresa (abiertos y cerrados de 60 días) por tipo y embarcación, para vincular offline. `ids_locales` (JSON). | — |
| `formulario_items` | `formulario_items` | Banco de preguntas (catálogo). Desde v63: `potencialidad` (ALTA/MEDIA) y `aplica_por_buzo`, usados por Inspección Searov. | 406 |

## Registro de Visita, Extintores R-004, Vehículos y PROSESSO

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `visitas_tecnicas` | `visitas_tecnicas_pendientes` | Cabecera común. `tipo_actividad` distingue R-003, R-004, R-008 (vehículos), `MANTENCION_PROSESSO`. Sin `empresa_id` local (filtrar con JOIN a `usuarios`). | 401 |
| `visitas_checklists` | `visitas_checklists_pendientes` | Checklists anexos a una visita, respuestas en JSON. | 16 |
| `formulario_campos_extra` | `formulario_campos_extra` | Campos adicionales por checklist (ej. patente, kilometraje). | 6 |
| `extintores` | `extintores_pendientes` | Un registro por extintor inspeccionado (R-004). | 73 |
| `mantenciones_prosesso` | `mantenciones_prosesso_pendientes` | Extintores intervenidos en una mantención PROSESSO. | 25 |
| `visita_respuestas` | `visita_respuestas_pendientes` | Respuestas normalizadas de visitas. **0 filas**: pendiente de confirmar si está en uso. | 0 |

## Hidroser

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `hidroser_listas` | `hidroser_listas` | Listas disponibles (hoy: Grúas Horquillas, usa preguntas `VISITA_R012`). | 1 |
| `hidroser_inspecciones` | `hidroser_inspecciones_pendientes` | Cabecera, campos extra, dos firmas. | 1450 |
| `hidroser_respuestas` | `hidroser_respuestas_pendientes` | Respuestas por pregunta (`item_id` → `formulario_items`). | 31010 |

## Merieux

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `merieux_visitas` | `merieux_visitas_pendientes` | Cabecera común de visitas y extintores Merieux. | 2 |
| `merieux_visita_respuestas` | `merieux_visita_respuestas_pendientes` | Checklist opcional (Vehículos Livianos). | 0 |
| `merieux_extintores` | `merieux_extintores_pendientes` | Extintores de una mantención Merieux. | 1 |

## AST

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `ast_informes` | `ast_informes_pendientes` | Cabecera (área, centro, contratista, descripción). Correlativo propio. `tickets_generados_at` (solo Supabase): cuándo se generaron sus tickets. | 306 |
| `ast_hallazgos` | `ast_hallazgos_pendientes` | Hallazgos numerados con título, detalle y foto. `repite_hallazgo_id` + `vinculo_tipo`: hallazgo anterior que repite (tickets AST). Local además `repite_titulo`, `repite_ref` (solo para mostrar). | 114 |
| — | `ast_hallazgos_abiertos` (v69) | Caché que baja el sync: hallazgos AST con ticket de la empresa (abiertos y cerrados de 60 días), para "Repetir hallazgo pendiente" offline. `ids_ocurrencias` (JSON). | — |
| `ast_evidencias` | — | Fotos de hallazgos y galería. | 1159 |
| `ast_correlativo_counters` | — | Contador global AST por año. Desde 2026-10-29 solo respaldo (filas sin empresa); se usa `numeradores_informe`. | 1 |

## Equipamiento de Buceo (SAL/SAM)

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `buceo_equipamiento_listas` | `buceo_equipamiento_listas` | Listas `BUCEO_SAL_20M` y `BUCEO_SAM_36M`. | 2 |
| `buceo_equipamiento_items` | `buceo_equipamiento_items` | Preguntas por lista; `aplica_por_buzo` repite la pregunta por buzo. | 136 |
| `buceo_equipamiento_inspecciones` | `buceo_equipamiento_inspecciones_pendientes` | Cabecera. | 2 |
| `buceo_equipamiento_respuestas` | `buceo_equipamiento_respuestas_pendientes` | Respuestas. | 12 |
| `buceo_equipamiento_numeradores` | — | Numerador global por lista. Desde 2026-10-29 solo respaldo; se usa `numeradores_informe`. | 0 |

## Registro de inmersiones

Desde 2026-11-18 (app v65 local; v66 vuelve opcional `actividad_id`). Tablas de Supabase creadas por `supabase_migration_registro_inmersiones_v1.sql`
(**ejecutada el 2026-11-18**: las tablas ya existen en Supabase, vacías). Ficha: [registro-inmersiones](../modulos/registro-inmersiones.md).

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `registros_inmersion` | `registros_inmersion_pendientes` | Cabecera: 1 vigente por `actividad_id` (inspección de buceo; nulo = registro sin inspección, desde v66 local y `supabase_migration_registro_inmersiones_v2_sin_inspeccion.sql`, ejecutado 2026-11-18), copias del día (centro, contratista, N° inspección, profundidad autorizada), `origen`, `estado_final`, `numero`/`correlativo` (RI-NNNN, trigger), `pdf_url`, `pdf_version`. Local: `pdf_path_local`, `subido`, `eliminado`. | 0 |
| `registro_inmersion_buzos` | `registro_inmersion_buzos_pendientes` | Una fila por persona: `personal_id` (nulo si es nueva), nombre, RUT, cargo, `realizo_inmersion`, resumen (`profundidad_maxima_m`, `tiempo_total_min`, `cantidad_inmersiones`, `excede_autorizada`), `marcado_rojo`, equipo (series normalizadas), nota. | 0 |
| `registro_inmersion_inmersiones` | `registro_inmersion_inmersiones_pendientes` | Una fila por bajada: `orden`, profundidad, `hora_inicio` (+ `hora_inicio_editada`), `hora_termino`, `tiempo_min`, `excede_autorizada`. | 0 |
| `registro_inmersion_fotos` | `registro_inmersion_fotos_pendientes` | Fotos con `tipo` y `buzo_id` (nulo = galería general). Bucket `evidencias`, carpeta `inmersiones/<registro>/`. Local: `local_path`. | 0 |

Trigger `trg_registro_inmersion_numero` (número al pasar a `Finalizado`, no gasta números en reintentos) y
`trg_actividades_baja_registro_inmersion` (si la inspección pasa a `Eliminada`, el registro también).
Rama `Registro de inmersiones` en `historial_unificado`.

## Lavado de redes

Desde 2026-12-30 (SQLite v74). Creadas por `supabase_migration_lavado_redes_v1.sql` (**ejecutada el 2026-12-30**).
Ficha: [lavado-redes](../modulos/lavado-redes.md).

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `lavado_redes_fichas` | `lavado_redes_fichas_pendientes` | Una por jornada: fecha, centro escrito, puerto, talonario, ingreso y salida (+ `_editada`), nombres de quienes firman, `total_m2`, `correlativo`, PDF. Las firmas (imagen) solo en local. | 0 |
| `lavado_redes_operarios` | `lavado_redes_operarios_pendientes` | Una fila por persona: RUT normalizado y nombre. | 0 |
| `lavado_redes_detalle` | `lavado_redes_detalle_pendientes` | Una fila por red: tipo, parte, jaula, código, método, ancho, paredes, profundidad, `m2`, `m2_manual`. | 0 |
| función `lavado_redes_sugerencias(p_empresa_id)` | `lavado_redes_sugerencias` | Centros, personas, firmantes y códigos ya usados en la empresa (JSON). | — |

RLS: cada cuenta escribe lo suyo; el admin lee lo de sus empresas. Trigger `trg_lavado_redes_numero` (LR-NNNN al quedar
`Finalizado`, no gasta números en reintentos). Rama `Lavado de redes` en `historial_unificado`, que desde esta migración tiene
la columna general `detalle` (jsonb; NULL en los demás módulos) y `historial_autorizado` la devuelve.
`supabase_migration_lavado_redes_v2_historial.sql` (**ejecutada el 2026-12-30**) le agrega `grupos`: redes por tipo y lavado.

## Turno

Desde 2026-11-24 (app v67 local). Tabla de Supabase creada por `supabase_migration_turno_v1.sql` (**ejecutada el
2026-11-24**: la tabla ya existe en Supabase, vacía). Ficha: [turno](../modulos/turno.md).

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `turnos` | `turnos` | Un turno del auditor: `usuario_id`, `empresa_id`, `area_id` (obligatorio), `centro_id` (opcional), `estado` (`ACTIVO`/`CERRADO`), `ingreso_fecha`, `egreso_estimado` (por defecto ingreso + 13; acortable, check entre ingreso e ingreso + 13 desde `supabase_migration_turno_v2.sql`; desde `supabase_migration_turno_v4.sql` (ejecutado 2026-11-29) solo egreso ≥ ingreso), `egreso_fecha` (nula si activo), `extraordinario` (sin uso desde 2026-11-25, siempre false), observaciones de ingreso y egreso, `ingreso_registrado_at` / `egreso_registrado_at` (cuándo se marcó), `app_version`. Local: `subido`, `eliminado`. | — |
| `turno_cierres` | `turno_cierres` (v68) | Cierre de un turno (1 por turno, `turno_id` único, borra en cascada): `desde`/`hasta`, `estado` (`BORRADOR`/`GENERADO`), indicadores `n_*` (centros, insp. buceo/emb, AST, reg. actividad, obs. buceo/emb, faenas suspendidas), tickets `tk_*` (creados, cerrados, solo creó/creó y cerró/solo cerró, estados actuales, a cargo), secciones JSONB (`folios`, `centros`, `suspensiones`, `informes_pendientes`, `hallazgos`, `servicios`, `puertos_cerrados`; en SQLite TEXT con JSON), `bitacora`, `pdf_url`, `pdf_version`, `pdf_generado_at`, `app_version`. Local: `subido`, `eliminado`, `pdf_path_local`. Supabase: `supabase_migration_turno_v3.sql` (ejecutado 2026-11-25). | — |
| `contratista_contactos` | — | Directorio por empresa: `empresa_id`, `contratista_id` (opcional), `contratista_nombre`, `contratista_clave` (generada, única por empresa), `actividad`, `supervisor`, `correo`, `fono`, `actualizado_por`. RLS: usuarios de la empresa. | — |

Índice único parcial `uq_turnos_activo_por_usuario` (un `ACTIVO` por usuario). Trigger `trg_turnos_before_write`
(`updated_at`; un turno `CERRADO` es de solo lectura: el trigger ignora cualquier cambio). RLS `turnos_owner_all`
(el dueño, solo en empresas suyas) y `turnos_admin_select`.

## Actividades Formativas

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `actividades` (`tipo_actividad` formativa) | `actividades_pendientes` | Cabecera con correlativo propio. Aquí sí se llena `empresa_id`. | — |
| `actividad_formativa_registros` | `actividades_formativas_pendientes` | Detalle: tipo, horario, asistentes, relator, HH con y sin relator. | 15 |
| — | `formativa_fotos_eliminadas` | Fotos borradas pendientes de eliminar en Storage. | — |

## Checklists Configurables (motor)

| Supabase | Local | Contenido | Filas |
|---|---|---|---:|
| `checklist_form_types` | igual | Tipos de formulario (hoy `generic_standard_form`). | 1 |
| `checklists` | igual | Definición: clave, nombre, prefijo de informe, versión publicada. | 8 |
| `checklist_versions` | igual | Versiones con snapshot de preguntas, campos y reglas. | 8 |
| `checklist_navigation_nodes` | igual | Tarjetas y grupos en Home por empresa. | 29 |
| `checklist_permission_grants` | igual | Quién puede usar cada checklist (empresa/rol/usuario). | 80 |
| `checklist_campo_definiciones` / `checklist_campo_asignaciones` | — | Catálogo de campos dinámicos y asignación a checklists. | 10 / 70 |
| `checklist_inspecciones` | `checklist_inspecciones_pendientes` | Cabecera de cada inspección. | 15 |
| `checklist_respuestas` | `checklist_respuestas_pendientes` | Respuestas. | 245 |
| `checklist_campo_valores` | `checklist_campo_valores_pendientes` | Valores de campos dinámicos. | 104 |
| `checklist_evidencias` | `checklist_evidencias_pendientes` | Fotos. | 0 |
| `checklist_correlativo_counters` | — | Correlativo global por checklist. Desde 2026-10-29 solo respaldo; se usa `numeradores_informe`. | 0 |

## Tickets y hallazgos (solo online)

| Supabase | Contenido | Filas |
|---|---|---:|
| `nc_hallazgos` | Hallazgo único por contexto (empresa + tipo + pregunta + embarcación, abierto). | 189 |
| `nc_hallazgo_ocurrencias` | Cada vez que el hallazgo aparece en un informe. | 326 |
| `tickets` | Expediente de seguimiento (origen, tipo, estado, quién lo tomó). Origen `AST`: `ast_hallazgo_id` (primer hallazgo, único) y `ast_informe_id` (AST de la última ocurrencia). | 323 |
| `ticket_items` | Observaciones a subsanar. `AST_HALLAZGO`: `referencia_id` = `ast_hallazgos.id` (único), `categoria` = correlativo del AST. `subsanado_via` (`TICKET`/`INSPECCION`), `subsanado_inspeccion_id`, `subsanado_respuesta_id` (2026-12-17). | 524 |
| `ticket_item_subsanaciones` | Evidencias de subsanación. `via`, `inspeccion_id`, `inspeccion_respuesta_id` (2026-12-17). | 140 |
| `ticket_historial_tomas` | Quién tomó/soltó el ticket. | 463 |
| `ticket_notificaciones` | Notificaciones del módulo. | 128 |
| `ticket_categorias` (local) | Categorías de ticket. | — |

## Correo

`correo_plantillas`, `correo_listas`, `correo_lista_destinatarios`,
`correo_configuracion`, `correo_usuario_asignacion`, `correo_pendientes`,
`correo_eventos` (trazabilidad). Todas con espejo local. Pocas filas (1 o 0) al
2026-10-22: el módulo está en etapa inicial.

## Cronograma (solo online)

**Programas de trabajo (desde 2026-12-07, script `supabase_migration_cronograma_programas_v1.sql`, aplicado el 2026-12-07):**

| Tabla | Contenido |
|---|---|
| `cronogramas` | Programa de un cliente y período: `cliente_nombre`, `cliente_empresa_id` (opcional), `fecha_inicio`, `fecha_fin` (check `cronogramas_periodo_chk`: fin > inicio y menos de 24 meses), `nombre`, `codigo`, `version`, `fecha_documento`, `elaborado_por`, `origen` (`MANUAL`/`EXCEL`), `visibilidad` (`TODAS`/`RESTRINGIDA`), borrado lógico (`eliminado`, `eliminado_at`, `eliminado_por`), `updated_by` (trigger, `auth.uid()`). |
| `cronograma_tareas` | Actividades: `numero`, `nombre`, `tipo_actividad` (`CHARLA`/`CAPACITACION`/`INSPECCION`/`PROTOCOLO`/`CHEQUEO`/`MEDIDA`/`OTRO`), `responsable_texto`, `expuestos`, `evidencia_esperada`, `fecha_programada`, `detalle`, `tipo_cierre` (`EVIDENCIA`/`MODULO`), `modulo_key` (obligatorio si `MODULO`), `orden`, `origen`, `importacion_id`, borrado lógico, `updated_by`. Desde v2 (aplicada 2026-12-07): `es_grupo` (grupo sin metas ni cumplimientos) y `tarea_padre_id` (subtarea de ese grupo; un solo nivel, check `cronograma_tareas_grupo_chk`; trigger diferido `trg_cronograma_tarea_padre` exige que el padre sea un grupo del mismo programa). Desde v3 (aplicada; verificado 2026-12-11): `frecuencia` (texto con check; NULL = meses a mano). Es una etiqueta: las metas siguen en `cronograma_tarea_metas`. Desde v4 (aplicada 2026-12-11): `dias_semana` (smallint 5/6/7, check `cronograma_tareas_dias_semana_chk`; NULL = lunes a viernes): días que corresponden en una actividad diaria. |
| `cronograma_tarea_metas` | Veces planificadas (0–31) por actividad, año y mes (PK `tarea_id, anio, mes`). |
| `cronograma_cumplimientos` | Cada vez realizada: `anio`, `mes`, `tipo` (`EVIDENCIA`/`MODULO`/`IMPORTADO`), `comentario`, archivo (`archivo_path`, `archivo_url`, `archivo_nombre`, `archivo_mime`), `modulo_key`, `registro_id` (registro del módulo; único entre los válidos), `estado` (`VALIDO`/`ANULADO`) con motivo y quién anuló, `realizado_at`. Un no admin solo puede pasar `VALIDO`→`ANULADO` (trigger `trg_cronograma_cumpl_solo_anular`). |
| `cronograma_importaciones` | Cada carga de Excel que terminó bien (se inserta al final): archivo, hoja, filas cargadas y omitidas, avisos, si incluyó lo realizado, `reemplazo` (si reemplazó las actividades anteriores). |
| `cronograma_accesos` | Empresas o personas que ven un programa `RESTRINGIDA`. |
| `cronograma_cambios` | Historial escrito solo por triggers: `accion` (`PROGRAMA_CREADO`/`PROGRAMA_MODIFICADO`/`PROGRAMA_ELIMINADO`/`ACTIVIDAD_AGREGADA`/`ACTIVIDAD_MODIFICADA`/`ACTIVIDAD_ELIMINADA`/`META_CAMBIADA`/`EXCEL_CARGADO`), `detalle` (jsonb: campos con antes y después), `tarea_id`, `usuario_id`, `created_at`. |

RLS: el admin del módulo (`cronograma_es_admin()`: admin de una empresa con `CRONOGRAMA_EMPRESAS` habilitado o superadmin; no basta `is_admin_user()`) crea y edita; quien ve el programa registra cumplimientos a su nombre, en actividades del programa y meses del período; sin DELETE. Ficha: [cronograma](../modulos/cronograma.md).

**Sistema anterior (sin uso desde 2026-12-07):**
`cronograma_clientes_empresas` (empresas cliente, independiente de `empresas`),
`cronograma_tipos_tarea`, `cronograma_plantillas`, `cronograma_plantilla_tareas`,
`cronograma_plantilla_asignaciones`, `cronograma_planes`, `cronograma_plan_tareas`,
`cronograma_tareas_programadas`, `cronograma_tareas_historial`,
`cronograma_tareas_evidencias`, `cronograma_tarea_inspecciones`,
`cronograma_grupos_usuarios`, `cronograma_grupo_usuarios`,
`cronograma_grupo_planes`, `cronograma_usuario_planes`, `cronograma_permisos`.
Casi todas con 0–1 filas al 2026-10-22.

## Historial

No tiene tablas propias. En línea usa la RPC `historial_autorizado(p_empresa_id, p_usuario_id, p_centro_id, p_modulo)`
(`SECURITY DEFINER`; filtra por rol: superadmin todo, admin su empresa, terreno lo suyo) sobre la vista
`historial_unificado`, que une actividades, visitas técnicas, Hidroser, AST, equipamiento de buceo, Merieux,
checklists configurables y registros de inmersión (verificado 2026-12-08). Columnas: id, modulo, tipo_registro,
estado, ubicacion, fecha_realizacion, numero_reporte, pdf_url, pdf_certificado_url, inspector_nombre,
numero_seguimiento, usuario_id, centro_id, embarcacion_id, empresa_id (+ `empresa_nombre` en la RPC).
`supabase_migration_historial_pre_zarpe_v1.sql` (aplicada; verificado 2026-12-08) suma `es_pre_zarpe`, `formato_informe` y `area_id` (área del centro o, sin centro, la de la actividad).
Sin conexión lee `actividades_pendientes` (solo inspecciones).
