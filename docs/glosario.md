# Glosario y traductor de códigos

> Última revisión: 2026-12-17. Traduce entre lo que ve el usuario, lo que dice el
> código y lo que guarda la base. Columna "Fuente de verdad" = dónde se valida
> realmente el valor; si dos lugares no coinciden, manda esa.

## Empresas

| Nombre | Rol |
|---|---|
| **Servimaf** | Empresa propia (dueña de la app). Tiene todos los módulos habilitados y actúa como empresa administradora ("super admin" = admin de Servimaf). Que Servimaf tenga un módulo **no** significa que un cliente lo use. |
| **Hidroser** | Ex-cliente (dejó de trabajar con Servimaf en 2026). Su módulo `HIDROSER` queda solo en Servimaf, con su historial. |
| **Searov SpA** | Servicio de buceo; demo del módulo `INSPECCION_SEAROV` (2026-10-29). |
| Demás empresas | Clientes: cada una ve solo sus módulos (ver [maestros](base-de-datos/maestros.md#módulos-habilitados-por-empresa-2026-10-22)). |

## Módulos: clave ↔ nombre en Inicio

| Clave (`modulo_key`) | Tarjeta en Inicio | Ficha |
|---|---|---|
| `INSPECCION` | Nueva Inspección – Barcos / Buceo | [ficha](modulos/inspeccion-buceo-embarcacion.md) |
| `INSPECCION_SEAROV` | Nueva Inspección – Barcos / Buceo (mismo nombre; preguntas y PDF de Searov) | [ficha](modulos/inspeccion-searov.md) |
| `VISITA_R003` | Registro de Visita – R-003 | [ficha](modulos/registro-visita.md) |
| `VISITA_ACTIVIDADES_VEHICULOS` | Registro de Actividades – Checklist Vehículos Livianos | [ficha](modulos/actividades-vehiculos.md) |
| `ACTIVIDADES_FORMATIVAS` | Registro de Actividad (charlas, capacitaciones) | [ficha](modulos/actividades-formativas.md) |
| `VISITA_R004` | Inspección Extintores | [ficha](modulos/inspeccion-extintores.md) |
| `MANTENCION_PROSESSO` | Mantención – Servicio de Extintores | [ficha](modulos/mantencion-prosesso.md) |
| `HIDROSER` | Hidroser – Listas de chequeo | [ficha](modulos/hidroser.md) |
| `MERIEUX_VISITAS` / `MERIEUX_EXTINTORES` | Merieux · Visitas / Merieux · Extintores | [ficha](modulos/merieux.md) |
| `AST` | AST – Análisis Seguro de Trabajo | [ficha](modulos/ast.md) |
| `BUCEO_EQUIPAMIENTO` | Eq. Buceo – SAL / SAM | [ficha](modulos/equipamiento-buceo.md) |
| `REGISTRO_INMERSIONES` | Registro de inmersiones – Profundidad y tiempo por buzo (también contador en `numeradores_informe`; folio `RI-NNNN`) | [ficha](modulos/registro-inmersiones.md) |
| `LAVADO_REDES` | Lavado de redes – Ficha de trabajo diario (también contador en `numeradores_informe`; folio `LR-NNNN`) | [ficha](modulos/lavado-redes.md) |
| `TURNO` | Turno – Ingreso y salida | [ficha](modulos/turno.md) |
| `TICKETS` | Tickets | [ficha](modulos/tickets.md) |
| `HISTORY` | Historial | [ficha](modulos/historial.md) |
| `ADMIN` | Admin Maestros | [ficha](modulos/administracion.md) |
| `EMAIL_OUTBOX` / `EMAIL_ADMIN` / `EMAIL_TEST` | Bandeja correos / Admin Correos / Correo prueba | [ficha](modulos/correo.md) |
| `CRONOGRAMA_EMPRESAS` / `CRONOGRAMA_PLANTILLAS` | Programa de trabajo (ex Cronograma; PGR) / Plantillas Cronograma (tarjeta escondida desde 2026-12-17, sistema viejo) | [ficha](modulos/cronograma.md) |
| `RENDICIONES` | Rendiciones – Gastos (sin implementar) | [ficha](modulos/rendiciones.md) |

Ojo: "Registro de Actividad**es**" (vehículos) y "Registro de Actividad" (formativas) son módulos distintos.

## Checklists: código ↔ nombre

| Código(s) | Nombre | Estado |
|---|---|---|
| `INSPECCION_BUCEO` | Inspección de Buceo | Vigente |
| `INSPECCION_EMBARCACION` | Inspección de Embarcación | Vigente |
| `BITACORA` | Bitácora (puerto cerrado, sin checklist) | Vigente |
| `VISITA_R004` | Inspección Extintores | Vigente (módulo propio) |
| `VISITA_R005`, `VISITA_005`, `ELECTRICIDAD_R005` | Insp. Condiciones Eléctricas | Vigente (los dos últimos son alias antiguos) |
| `VISITA_R006`, `VISITA_006`, `PISOS_R006` | Insp. Pisos y Superficies | Vigente (alias antiguos) |
| `VISITA_R008`, `VEHICULOS_R008` | Chequeo Vehículos Livianos | Vigente |
| `VISITA_R011`, `SOLDADORA_R011` | Chequeo Máquina Soldadora | Vigente |
| `VISITA_R012` = lista Hidroser `GRUA_HORQUILLA_PFA` | Verificación Grúas Horquillas | Solo en módulo Hidroser |
| `VISITA_CHEQUEO_*` (= `VISITA_R013`–`R017` en etiquetas) | Herramientas (5) versión vieja | **Oculto** desde 2026-10-22; reemplazado por `chq_*` |
| `chq_herramientas_manuales`, `chq_soldadora_arco`, `chq_taladro_destornillador`, `chq_esmeril_angular`, `chq_extension_electrica` | Herramientas y Equipos (motor) | Vigente |
| `chq_equipo_critico`, `chq_paradas_emergencia_cintas`, `chq_transpaleta_manual` | Equipos Críticos (motor) | Vigente |
| `BUCEO_SAL_20M` / `BUCEO_SAM_36M` | Equipo SAL (20 m) / SAM (36 m) | Vigente |
| `MANTENCION_PROSESSO` | Mantención de extintores (9 puntos) | Vigente |

Las etiquetas visibles salen de `lib/features/visits/domain/visit_checklist_labels.dart`.

## Estados

| Entidad | Valores en la base | Etiqueta en la app | Fuente de verdad |
|---|---|---|---|
| Inspección / informe | `En Progreso`, `En Seguimiento` (+ `Habilitada`, `Suspendida`, `Rechazada`, `Finalizada`, `Eliminada`) | Borrador / Finalizado | Enum `estado_actividad` en `actividades.estado_final` |
| Ticket | `ABIERTO`, `TOMADO`, `PARCIAL`, `FINALIZADO_PENDIENTE_REVISION`, `CERRADO` | Abierto, Tomado, Parcial, Pendiente de revisión, Cerrado | Check `tickets_estado_check` (columna texto) + `TicketEstado` en código |
| Ticket (legado) | Enum `estado_ticket`: `Abierto, Tomado, En Progreso, Resuelto, Cerrado, Cancelado` | — | **Sin uso**: solo lo usa `ticket_historial` (vacía). No usar. |
| Origen de ticket | `INSPECCION`, `SOLICITUD`, `AST` (desde 2026-11-29) | Inspección (azul), Solicitud (gris), AST (cian) en la franja de la tarjeta | Check `tickets_origen_check` + `TicketOrigen` en código |
| Tipo de ticket (dashboard) | Derivado, no es columna: `SOLICITUD` si origen = SOLICITUD; `AST` si origen o `tipo_inspeccion` = AST; si no `BUCEO` / `EMBARCACION` según `tipo_inspeccion` | Buceo (azul), Embarcación (naranja), AST (cian #00838F), Solicitud (gris) | `tipoTicket()` en `dashboard-jfinnova/src/services/tickets.calc.ts` |
| Origen de ítem de ticket | `RESPUESTA_INSPECCION`, `FOTO_OBSERVACION`, `MANUAL`, `AST_HALLAZGO` (desde 2026-11-29) | — | Check `ticket_items_origen_item_check` + `TicketItemOrigen` |
| Vínculo de hallazgo AST o foto con observación | `MANUAL`, `SUGERENCIA`, `AUTOMATICO`, `DESCARTADO` | "Repite un hallazgo pendiente" / sugerencia aceptada / vinculado por el sync / "No es el mismo" | Checks `ast_hallazgos_vinculo_tipo_check` y `registro_fotografico_vinculo_tipo_check` + `AstVinculoTipo` ([AST](decisiones/tickets-ast-vinculo-hallazgo.md), [fotos](decisiones/tickets-fotos-observacion-vinculo.md)) |
| Registro de inmersiones | `Borrador`, `Finalizado`, `Eliminada` | Borrador / Finalizado | Check en `registros_inmersion.estado_final` + `RegistroInmersionEstado` en código |
| Cierre de turno | `BORRADOR`, `GENERADO` | Cierre en borrador / Cierre con PDF | Check en `turno_cierres.estado` + `CierreEstado` en código |
| Turno | `ACTIVO`, `CERRADO` | Turno activo / Mis turnos ("vencido" se calcula, no se guarda) | Check en `turnos.estado` + `TurnoEstado` en código |
| Origen del registro de inmersiones | `AVISO_FINALIZAR`, `TARJETA_INICIO` | — (aviso al finalizar la inspección / tarjeta de Inicio) | Check en `registros_inmersion.origen` + `RegistroInmersionOrigen` |
| Tipo de foto de inmersión | `PROFUNDIMETRO`, `DISPOSITIVO`, `BUZO_GENERAL`, `GENERAL` | Profundímetro, Dispositivo, Foto del buzo, Galería general | Check en `registro_inmersion_fotos.tipo` + `RegistroInmersionFotoTipo` |
| Lavado de redes | `Borrador` (solo en el teléfono), `Finalizado`, `Eliminada` | Borrador / Finalizado | Check en `lavado_redes_fichas.estado_final` + `LavadoEstado` |
| Tipo de red | `PECERA`, `LOBERA`, `OTRA` | Red pecera, Red lobera, Otra (texto) | Check en `lavado_redes_detalle.tipo_red` + `TipoRed` |
| Parte de la lobera | `LATERAL`, `TAPA_FRONTAL`, `CIELO`, `OTRA` | Lateral, Tapa frontal, Cielo, Otra (texto) | Check en `lavado_redes_detalle.parte` + `ParteRed` |
| Método de lavado | `DISCO`, `LANZA`, `OTRO` | Disco, Lanza, Otro (texto) | Check en `lavado_redes_detalle.metodo` + `MetodoLavado` |
| Estado del puerto | `NORMAL`, `CERRADO`, `OTRO` | Normal, Cerrado, Otro (texto) | Check en `lavado_redes_fichas.estado_puerto` + `EstadoPuerto` |
| Vía de subsanación | `TICKET`, `INSPECCION` (2026-12-17) | "Subsanado" / "Subsanado en inspección" | `ticket_items.subsanado_via` y `ticket_item_subsanaciones.via` (checks), `supabase_migration_tickets_subsanar_en_inspeccion_v1.sql` (aplicada 2026-12-17); `TicketItemModel.subsanadoVia` |
| Acción del historial de ticket | `TOMADO`, `SOLTADO`, `FINALIZADO`, `REVISADO_APROBADO`, `REVISADO_RECHAZADO`, `REABIERTO`, `NUEVA_OCURRENCIA`, `SUBSANADO_EN_INSPECCION` (2026-12-17) | "Subsanó en inspección (envió a revisión)" | Check `ticket_historial_tomas_accion_check` + `TicketHistorialAccion`; dashboard `TICKET_ACCION_LABELS` |
| Tipo de ticket | `REVISION_OBSERVACIONES`, `SOLICITUD` | Revisión de observaciones, Solicitud | Check `tickets_tipo_ticket_check` |
| Cierre de actividad del cronograma | `EVIDENCIA`, `MODULO` | Evidencia / Con un módulo de la app | Check en `cronograma_tareas.tipo_cierre` + `TipoCierre` |
| Frecuencia de una actividad del programa | `DIARIA`, `SEMANAL`, `QUINCENAL`, `MENSUAL`, `BIMESTRAL`, `TRIMESTRAL`, `CUATRIMESTRAL`, `SEMESTRAL`, `ANUAL`, `UNICA` (NULL = meses a mano) | Diaria / Semanal / … / Anual / Una vez (columna FRECUENCIA del Excel; "Elegir meses" si es NULL). Diaria = 1 meta al mes, cumplida en proporción a los días hechos; Semanal/Quincenal = 1 por tramo del mes | Check `cronograma_tareas_frecuencia_chk` (v3, aplicada) + `Frecuencia` |
| Días que corresponden (actividad diaria) | `5`, `6`, `7` (NULL = 5) | Lunes a viernes / Lunes a sábado / Todos los días | Check `cronograma_tareas_dias_semana_chk` (v4, aplicada) + `DiasSemana` |
| Tipo de actividad del programa | `CHARLA`, `CAPACITACION`, `INSPECCION`, `PROTOCOLO`, `CHEQUEO`, `MEDIDA`, `OTRO` | Charla / Capacitación / Inspección / Protocolo / Chequeo / Medida / Otro (columna TIPO del Excel) | Check en `cronograma_tareas.tipo_actividad` + `TipoActividad` |
| Destino de actividad del programa (`modulo_key`) | `ACTIVIDADES_FORMATIVAS`, `VISITA_R003`, `VISITA_R004`, `VISITA_ACTIVIDADES_VEHICULOS`, `AST` (o `tipo_cierre = EVIDENCIA`) | Registro de Actividad / Registro de Visita / Inspección Extintores / Checklist Vehículos / AST / Evidencia (columna REGISTRO EN APP del Excel) | `destinosPrograma` en `programa.dart`; sin check en la base (texto libre validado en la app) |
| Cumplimiento del cronograma (tipo) | `EVIDENCIA`, `MODULO`, `IMPORTADO` | Evidencia / Módulo X / Importado del Excel | Check en `cronograma_cumplimientos.tipo` + `TipoCumplimiento` |
| Cumplimiento del cronograma (estado) | `VALIDO`, `ANULADO` | (los anulados no se muestran) | Check en `cronograma_cumplimientos.estado` |
| Cambio del historial del programa | `PROGRAMA_CREADO`, `PROGRAMA_MODIFICADO`, `PROGRAMA_ELIMINADO`, `ACTIVIDAD_AGREGADA`, `ACTIVIDAD_MODIFICADA`, `ACTIVIDAD_ELIMINADA`, `META_CAMBIADA`, `EXCEL_CARGADO` | Texto armado por `describirCambio` ("Creó el programa…", "Modificó «X»…") | Check en `cronograma_cambios.accion` + `describirCambio` |
| Visibilidad de programa | `TODAS`, `RESTRINGIDA` | Todas las empresas con el módulo / Solo empresas o personas elegidas | Check en `cronogramas.visibilidad` |
| Origen de programa / actividad | `MANUAL`, `EXCEL` | Creado a mano / Excel | Checks en `cronogramas.origen` y `cronograma_tareas.origen` |

## Respuestas y criticidad

| Base | App / PDF |
|---|---|
| `C` | Cumple (verde) |
| `NC` | No cumple (rojo, exige observación) |
| `N/A` (`NA` en PROSESSO) | No aplica |
| Motor configurable: Sí / No / No aplica | Cumple / No cumple / No aplica |

Formato del informe de inspección (`actividades.formato_informe`, interno):
`NULL`/`ESTANDAR` = Inspección; `SEAROV` = [Inspección Searov](modulos/inspeccion-searov.md);
`SEGURIDAD` / `HABITABILIDAD` = pautas ponderadas de embarcación (banco `INSPECCION_EMBARCACION_SEGURIDAD` /
`_HABITABILIDAD`). Nombres visibles (`TipoInspeccion.opciones` en `lib/features/inspection/domain/tipos_inspeccion.dart`):
"Inspección de buceo", "Embarcación · Original", "Embarcación · Seguridad", "Embarcación · Habitabilidad".
Resultado de las pautas (`estado_faena`, `ResultadoPauta` en `resultado_pauta.dart`): `CUMPLE CONFORME` /
`CUMPLE CON OBSERVACIONES` / `NO CUMPLE` (pesos 1-2-3-4, umbral 80 %; ver
[PESOS_Y_RESULTADO](planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md)).
Potencialidad (`formulario_items.potencialidad`, solo Searov embarcación): `ALTA` / `MEDIA`;
resultado `FAENA AUTORIZADA` / `AUTORIZADA CONDICIONAL` / `RECHAZADA` en `estado_faena`.

Criticidad: inspecciones `Tolerable / Moderado / Intolerable` ↔ tickets
`Bajo / Medio / Alto / Intolerable` ([decisión](decisiones/dos-escalas-criticidad.md)).
`Importante` (enum `nivel_criticidad`, desde 2026-12-08): solo en las pautas de embarcación; peso 3, se trata
como Moderado para el resultado (no bloquea) y equivale a Alto en tickets. Se guarda tal cual en `nc_hallazgos.criticidad`.
Fotos con observación (desde 2026-12-15, `registro_fotografico.criticidad`, `DescuentoFotos` en `descuento_fotos.dart`):
`Tolerable / Moderado / Importante / Intolerable`, elegida por el auditor; resta 0,5 / 1 / 1,5 / 2 puntos del % de
cumplimiento (tope 10, sin bajar de 80). No se pide en Searov. NULL = foto anterior, no resta
([decisión](decisiones/fotos-observacion-cumplimiento.md)).

## Términos de negocio

| Término | Significado |
|---|---|
| AST | Análisis Seguro de Trabajo. |
| NC | No conformidad (respuesta "No cumple"). |
| Hallazgo | NC único por contexto (pregunta + embarcación) que se sigue con un ticket. |
| Ocurrencia | Cada vez que un hallazgo reaparece en un informe (inspección o AST). |
| Hallazgo AST pendiente | Hallazgo AST con ticket abierto; al repetirse en otro AST se vincula para sumarse al mismo ticket. |
| Subsanación | Corrección de un ítem del ticket, con foto de evidencia. |
| Tipo de informe (inspección) | **Inicial** (`numero_seguimiento = 0`), **Consecutiva** (`numero_seguimiento = 1`) o **Pre zarpe** (`es_pre_zarpe = true`, `numero_seguimiento = 0`, sin centro, estado guardado `HABILITADA` y mostrado "Servicio Habilitado"). Código: `TipoInforme` en `lib/features/inspection/domain/tipos_inspeccion.dart`. |
| Tipo de inspección (nombre visible) | `INSPECCION_BUCEO` = "Inspección de buceo", `INSPECCION_EMBARCACION` = "Embarcación · Original" (desde 2026-12-08, `TipoInspeccion.etiqueta`). El código no cambia. |
| Faena | Trabajo de buceo en un centro; puede quedar habilitada o no según verificaciones. Con el puerto cerrado queda `NO APLICA` (`actividades.estado_faena`, desde 2026-12-08; `estadoFaenaSegunPuerto` en `tipos_inspeccion.dart`). |
| Centro | Centro de cultivo o planta donde se inspecciona. |
| SAL / SAM | Sistemas de buceo para faenas de 20 m / 36 m. |
| HH | Horas-hombre (actividades formativas). |
| R-003, R-004… | Código de cada formulario/registro (ej. R-003 = Registro de Visita, R-004 = Extintores). Origen de la numeración: pendiente de confirmar. |
| N° de informe / correlativo | Número oficial asignado por Supabase al finalizar. Continuo por empresa y tipo de informe; no se reutiliza (desde 2026-10-29). |
| Borrador | Registro `En Progreso` guardado en el teléfono. |
| Módulo genérico | Tarjeta del motor de checklists configurables: misma pantalla y encabezado base, distinto checklist. Se crea con datos (skill `nuevo-checklist`). |
| Módulo normal | Módulo con código propio (pantalla, tablas, sync, PDF), registrado en `ModuleRegistry` (skill `nuevo-modulo`). |
| Tarjeta suelta / grupo | Las dos formas de mostrar módulos genéricos en Inicio: una tarjeta por checklist, o una tarjeta que agrupa varios. |
| Grupo / subtarea (Programa de trabajo) | Grupo: actividad que solo agrupa (`cronograma_tareas.es_grupo = true`, sin metas ni cumplimientos), ej. una medida de control con varias acciones. Subtarea: actividad de un grupo (`tarea_padre_id`); se realiza y cuenta en el %. En código `TareaPrograma.esGrupo` / `padreId`. |
