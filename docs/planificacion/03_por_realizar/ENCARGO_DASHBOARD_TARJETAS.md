# Encargo para el dashboard: tarjetas e informes (2026-12-11)

> **Para:** Claude del proyecto `C:\src\Proyectos\jf_innova_web\dashboard-jfinnova`.
> **De:** la app JF Innova (Flutter), repo `C:\src\Proyectos\jf_innova_app`.
> Resume lo que cambió en la app desde el módulo **Turno** (2026-11-24) hasta hoy y lo que eso le pide al dashboard:
> tarjetas nuevas, tarjetas actualizadas e informes.
> No es una especificación cerrada: **analiza cada punto contra el código y la base real** y propón cómo hacerlo
> antes de implementar. Donde hay una recomendación, es eso, una recomendación.

## Cómo usar este archivo

- **Se trabaja de a un punto por vez** (Mati lo quiere así). Cada sección se puede leer sola, pero **el punto 0 aplica a
  todos** y conviene hacerlo primero: si no, las tarjetas nuevas nacen con datos de criticidad errados.
- Por cada punto: (1) revisa qué hay hoy en `src/` y en Supabase (solo lectura), (2) propón el diseño y los datos a
  Mati, (3) implementa, (4) marca el estado en la tabla de abajo con fecha y commit.
- Fuente de verdad de los datos: el código de la app y las migraciones `supabase_*.sql` de su raíz. Un script en el
  repo **no prueba** que esté aplicado: confirma en la base.
- Los pendientes viejos siguen en [PENDIENTES_DASHBOARD.md](PENDIENTES_DASHBOARD.md); aquí se citan para no repetirlos.

| # | Punto | Prioridad | Estado |
|---|---|---|---|
| 0 | [Reglas para todo: criticidad correcta y origen de cada dato](#0-reglas-para-todo-criticidad-correcta-y-origen-de-cada-dato) | **Primero** | **Hecho 2026-12-11** (dashboard sin commit aún; RPC aplicada) |
| 1 | [Turno (en turno ahora + datos para los informes)](#1-turno) | Alta | **Hecho 2026-12-11** (dashboard sin commit aún; sin cambios en la base) |
| 2 | [Inspecciones de buceo (tarjeta sola)](#2-inspecciones-de-buceo-tarjeta-sola) | Alta | **Hecho 2026-12-11** (dashboard sin commit aún; sin cambios en la base) |
| 3 | [Inspecciones de embarcación (3 pautas)](#3-inspecciones-de-embarcación-3-pautas) | Alta | **Hecho 2026-12-11** (pautas por separado + general = promedio; pre zarpe aparte) |
| 4 | [Pre zarpe](#4-pre-zarpe) | Media | **Hecho 2026-12-11** (fuera del cumplimiento general) |
| 5 | [Tickets](#5-tickets) | Media | **Hecho 2026-12-21** (pauta de embarcación y tipo de informe en resumen, filtros y listado; commit a776cd7) |
| 6 | [Transversal: criticidad Importante, NO APLICA y puerto_abierto](#6-transversal-criticidad-importante-no-aplica-y-puerto_abierto) | Junto con 2-3 | **Hecho 2026-12-11** |
| 7 | [Informes: agregar todo, trimestral y anual, guardar plantillas, ocultar lo antiguo](#7-informes-agregar-todo-anual-y-ocultar-el-reporte-antiguo) | Alta | **Hecho 2026-12-21** (7.1 piezas nuevas, 7.2 trimestral y anual, 7.3 verificado; 7.4 código listo, falta aplicar la tabla `informe_plantillas` con OK de Mati; commit 1e9de88) |
| 8 | [Registro de inmersiones](#8-registro-de-inmersiones) | Baja | **Hecho 2026-12-21** (tarjeta + detalle por registro y por buzo + pieza del informe; commit 0baa302) |
| 9 | [Programa de trabajo (cronograma)](#9-programa-de-trabajo-cronograma--todavía-no) | **Todavía no** | En espera |

---

## 0. Reglas para todo: criticidad correcta y origen de cada dato

### 0.1 Arreglar la criticidad (Mati, 2026-12-11: "que no haya nada erróneo en los datos")

**Problema.** El dashboard muestra la criticidad **fija de la pregunta** (`formulario_items.criticidad`), pero el PDF,
los tickets y `nc_hallazgos` usan la que **quedó en la inspección** (`inspeccion_respuestas.criticidad_registrada`).
En 852 de 1.123 No cumple desde el 2026-03-29 son distintas: el mismo hallazgo dice "Moderado" en el PDF e
"Intolerable" en el dashboard (de ahí los "demasiados Intolerables"). Hoy `criticidad_registrada` solo aparece en
`src/types/actividad.types.ts`: no se lee en ningún servicio.

**Regla a aplicar en todo el dashboard (tarjetas, explorador, paneles, informes):**
- Usar `inspeccion_respuestas.criticidad_registrada`.
- **Respaldo:** si es NULL **o la respuesta es anterior al 2026-03-29**, usar la fija de la pregunta. Antes de esa
  fecha la app guardó todo como "Tolerable" por un error y no se puede recuperar (no usar ese dato en métricas).
- **Pautas de embarcación Seguridad/Habitabilidad:** cada pregunta tiene la criticidad **que definimos** (la del Excel
  del cliente, cargada en `formulario_items`), con sus pesos 1-2-3-4. El auditor **no la puede cambiar**: la registrada
  siempre es igual a la de la pregunta. El dashboard debe mostrar **esa** criticidad y nunca recalcularla ni
  reinterpretarla. Verifícalo en la base (registrada = fija en todas las respuestas de esas pautas) y, si alguna no
  coincide, avisa a Mati en vez de corregirla por tu cuenta.
- Top de No cumple agrupado **por pregunta**: ahí no hay una sola registrada; mostrar la de la pregunta con el
  rótulo "criticidad de la pregunta" (o la más frecuente registrada; propón cuál).
- `get_reporte_resumen` (función de Supabase que alimenta informes) usa `fi.criticidad`: hace falta una **versión
  nueva** con el mismo criterio, en una migración nueva (no editar la existente). Es escritura en Supabase:
  **pedir OK a Mati antes de aplicarla.**

Archivos y líneas (revisados el 2026-11-08, pueden haberse movido):
[PENDIENTES_DASHBOARD §1](PENDIENTES_DASHBOARD.md#1-criticidad-usar-la-registrada-y-no-la-fija).
Contexto: `jf_innova_app/docs/planificacion/03_por_realizar/CRITICIDAD_BACKLOG.md`.

**Al validar:** para unas cuantas inspecciones recientes, la criticidad de cada No cumple en el dashboard debe ser
la misma del PDF de la app.

**Hecho (dashboard, 2026-12-11).**
- Regla única en `src/services/criticidad.calc.ts` (con tests), igual al PDF de la app (`deferred_pdf_service.dart`):
  pautas Seguridad/Habitabilidad → fija; registrada NULL o inspección anterior al 2026-03-29 → fija; si no, la
  registrada. Verificado en la base: el error "todo Tolerable" termina la semana del 23-03; en las pautas la registrada
  = fija en el 100 % (solo hay 1 Seguridad y 0 Habitabilidad); `formato_informe` es NULL en las estándar.
- Aplicada en detalle por inspección (browsers, ranking, informes semanal/mensual), análisis de NC y top 5.
  Las 5 verificaciones de buceo siguen fijas en "Intolerable" (Mati). Peso y % de cumplimiento no cambian.
- Top agrupado por pregunta: la registrada **más frecuente** (empate → la más grave) y el desglose al lado
  ("4 Moderado · 2 Tolerable"); el filtro por criticidad cuenta solo esa criticidad.
- Efecto: Intolerables de buceo 804 → 134 de 959 NC; embarcación 172 → 71 de 358.
- RPC `get_reporte_resumen`: versión nueva `supabase/migrations/20261211_reporte_resumen_criticidad_registrada.sql`,
  **aplicada** con OK de Mati; solo cambia la criticidad del top 5 (mismas preguntas y cantidades).
- De paso: el análisis de NC ya no se corta en 1.000 filas (consulta en lotes y paginada).

**0.2 (preparado):** `InspeccionDetalleItem` ya trae `formato` (pauta) y `esPreZarpe`, y el área de un pre zarpe sale
de `actividades.area_id`. Mostrarlos (columnas, filtros, contador aparte) se hace en los puntos 2 a 5.

### 0.2 Que se sepa de dónde viene cada dato

Con las pautas, el pre zarpe y los tickets de AST, una observación ya no viene de un solo lugar. **Toda tarjeta,
lista o tabla nueva (o actualizada) debe permitir ver el origen de cada observación / No cumple / ticket**, como
mínimo:

| Dato | De dónde sale |
|---|---|
| Módulo | `actividades.tipo_actividad` (`INSPECCION_BUCEO`, `INSPECCION_EMBARCACION`…), AST, registro de actividad |
| Pauta (embarcación) | `actividades.formato_informe` (`ESTANDAR`, `SEGURIDAD`, `HABITABILIDAD`) |
| Tipo de informe | Inicial / Consecutiva (`numero_seguimiento`) / **Pre zarpe** (`es_pre_zarpe`) |
| N° de informe y PDF | `actividades.numero_informe` y su PDF |
| Auditor | `actividades.usuario_id` → `usuarios` |
| Lugar | centro → área; si no hay centro (pre zarpe), `actividades.area_id` |
| Servicio / embarcación | contratista y embarcación de la actividad |
| Ticket asociado | `tickets.inspeccion_id` (inspecciones) o el AST de origen |

Recomendación: que al pinchar un número se llegue al detalle con esas columnas y el enlace al PDF, igual que hoy
hacen los paneles de detalle. Y que los filtros (módulo, pauta, tipo de informe) sean los mismos en tarjetas,
explorador e informes, para que las cifras cuadren entre sí.

---

## 1. Turno

**Qué pasó en la app.** Módulo nuevo `TURNO` (AquaChile y Servimaf, desde 2026-11-24): el auditor registra su
ingreso (área obligatoria, centro opcional), ve su turno activo y confirma la salida con la fecha real.

**El dashboard tiene que tomar los turnos de la base.** Hoy la tabla "Turnos" del informe semanal se **carga a mano**
(editor con localStorage: `src/modules/informes/semanal/TurnosEditor.tsx`, `KEY_TURNOS` en `semanal.config.ts`). Ese
puente se hizo cuando la app no tenía turnos; ya los tiene.

**Datos (Supabase).**
- `turnos`: `usuario_id`, `empresa_id`, `area_id`, `centro_id` (nullable), `estado` (`ACTIVO` / `CERRADO`),
  `ingreso_fecha`, `egreso_estimado`, `egreso_fecha` (null si activo), `extraordinario` (siempre false desde
  2026-11-25), `observacion_egreso`, `ingreso_registrado_at`, `egreso_registrado_at`.
- Un solo turno `ACTIVO` por usuario (índice único). Largo libre desde 2026-11-29 (antes 14 días fijos).
- "Vencido" **no se guarda**: es `ACTIVO` y hoy > `egreso_estimado` (casi siempre un auditor que olvidó cerrar).
- Offline: un turno aparece en la base recién cuando el celular sincroniza.
- RLS: el administrador lee los turnos de sus empresas. Verifica que el usuario del dashboard pueda leerlos.
- Cierre de turno: `turno_cierres` (+ `contratista_contactos`). **Está oculto en la app**, no usarlo aún.

**Qué se pide.**
1. **Tarjeta "En turno ahora"**: auditores con turno `ACTIVO` de la empresa, agrupados por área, con día del turno
   ("Día 5 de 14"), salida estimada y vencidos resaltados. Conteo por área y áreas sin nadie.
   Boceto en `jf_innova_app/docs/planificacion/02_en_progreso/PLAN_TURNO.md` §6.
2. **Tabla "Turnos" de los informes leída desde `turnos`** (ver también punto 7). Mapeo (PLAN_TURNO §6):
   `auditor` ← `usuarios.nombre_completo`, `zona` ← nombre del área (mismo mapeo de hoy: `AYSEN` → "Puerto
   Aysén"…), `ingreso` ← `ingreso_fecha`, `egreso` ← `egreso_fecha` (activo: vacío o estimado). Las jornadas sin
   actividad se siguen calculando como hoy (días del turno sin inspecciones, AST ni registro de actividad).
3. El editor a mano: recomendación, que pase a servir solo para **corregir o agregar** filas (hay turnos anteriores
   al 2026-11-24 que no están en la base), con los datos de la base cargados por defecto. Proponlo a Mati.

**Al validar:** un turno vencido sale distinto de uno activo; un auditor con dos turnos en el período sale dos veces.

**Hecho (dashboard, 2026-12-11).** La RLS de `turnos` sirvió tal cual (administradores). Tarjeta "En turno ahora" por
área (con áreas sin nadie, "Día X de Y", vencidos en ámbar) y detalle con los turnos del período. La tabla "Turnos" de
los informes sale de la base: un activo se cuenta hasta `egreso_estimado` ("16/12 est."), un vencido sale marcado; el
editor a mano quedó para corregir (por id del turno, con "volver al dato de la app") o agregar turnos que falten, y un
turno a mano que repite uno de la app deja de contarse. Se excluye el usuario de pruebas "Mati". Detalle en
`jf_innova_web/dashboard-jfinnova/docs/gestion-producto/planes/por-hacer/ENCARGO_TARJETAS_ESTADO.md`.

---

## 2. Inspecciones de buceo (tarjeta sola)

**Qué pasó.** Hoy la tarjeta "Inspecciones" (y "Cumplimiento General", "No Cumplimientos") mezcla Buceo y
Embarcación (`DashboardView.tsx`, ~líneas 213-350). Con las pautas nuevas de embarcación (punto 3) ya no tiene sentido
mezclarlas: **la idea es dejar Buceo en su propia tarjeta**.

**Datos.** `actividades.tipo_actividad = 'INSPECCION_BUCEO'`. Iniciales/consecutivas por `numero_seguimiento`
(0 / >0). Suspensión por `estado_faena`.

**Qué cambia para buceo (además de separarla):**
- **Pre zarpe** también existe en buceo (`es_pre_zarpe = true`, `numero_seguimiento = 0`): no contarlo como inicial.
  Ver punto 4.
- `estado_faena = 'NO APLICA'` (puerto cerrado, desde 2026-12-08). Ver punto 6.
- Criticidad con la regla del punto 0.1 y origen de cada No cumple con el punto 0.2.

**Qué se pide.** Analizar si basta con dividir la tarjeta actual o conviene rehacerla; proponer qué indicadores lleva
(inspecciones iniciales/consecutivas/pre zarpe, cumplimiento, NC DPR 24, suspensiones). Mantener lo que hoy funciona.

---

## 3. Inspecciones de embarcación (3 pautas)

**Qué pasó (2026-12-08).** La inspección de embarcación ahora tiene **3 pautas**, todas `tipo_actividad =
'INSPECCION_EMBARCACION'`, mismo correlativo de informe:

| Pauta | `actividades.formato_informe` | Resultado (en `estado_faena`) |
|---|---|---|
| Original (la de siempre) | `ESTANDAR` (o null en registros viejos; confirmar) | Como hoy |
| Seguridad (34 preguntas, 7 áreas) | `SEGURIDAD` | `CUMPLE CONFORME` / `CUMPLE CON OBSERVACIONES` / `NO CUMPLE` |
| Habitabilidad (24 preguntas, 4 áreas) | `HABITABILIDAD` | Igual que Seguridad |

- Las preguntas de las pautas están en `formulario_items` con clave `INSPECCION_EMBARCACION_SEGURIDAD` /
  `_HABITABILIDAD`. Criticidad **fija** por pregunta (Tolerable, Moderado, **Importante**, Intolerable).
- Resultado ponderado: pesos 1-2-3-4 por criticidad, umbral 80 %. **El % no se guarda en la base**: si el dashboard lo
  quiere mostrar, hay que calcularlo con las respuestas y los pesos. Reglas exactas y ejemplos:
  `jf_innova_app/docs/planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md`.

**Lo que dijeron (Mati, 2026-12-11):** "dejemos los datos de las 3 inspecciones nomás, pero separadas".

**Qué se pide.**
- Tarjeta de **Embarcación** que muestre las 3 pautas **por separado** (Original / Seguridad / Habitabilidad):
  cuántas, resultado de cada una y sus No cumple (con su origen, punto 0.2).
- **No sumar ni promediar** el cumplimiento entre pautas: son escalas distintas (la Original no usa resultado
  ponderado). Recomendación: una tarjeta Embarcación con 3 filas o segmentos, en vez de 3 tarjetas, para no llenar
  la pantalla; pero analízalo y propón.
- `esSuspendida` no debe tratar `NO CUMPLE` como suspensión (eso es de buceo).
- Donde hoy se agrupa por tipo de inspección (explorador, tablas, informes), separar por pauta.

---

## 4. Pre zarpe

**Qué pasó (2026-12-08).** Tercer tipo de informe junto a Inicial y Consecutiva, en buceo **y** embarcación.
- `actividades.es_pre_zarpe = true`, `numero_seguimiento = 0`.
- **Sin centro** (`centro_id` null). El área está en `actividades.area_id` (columna nueva). Hoy el dashboard saca el
  área desde el centro: un pre zarpe quedaría sin área.
- El servicio queda siempre "Servicio Habilitado"; `estado_faena = 'HABILITADA'` (o `NO APLICA` con puerto cerrado).
- Por qué es columna propia: `jf_innova_app/docs/decisiones/pre-zarpe-columna-propia.md`.

**Qué se pide.** No contarlo como inicial ni consecutiva; mostrarlo aparte (contador "Pre zarpe" en las tarjetas de
buceo y embarcación, y en explorador e informes). Área desde `area_id` cuando no hay centro.
Decidir con Mati si cuenta para el cumplimiento o solo como volumen (recomendación: solo volumen, porque siempre
queda "Habilitado").

---

## 5. Tickets

**Qué pasó.**
- 2026-11-29: tickets de **AST** (origen `AST`). El dashboard **ya lo hizo** (Rev.13, commit `d0298fb`): tipos Buceo,
  Embarcación, AST, Solicitud.
- 2026-12-08: las pautas Seguridad/Habitabilidad y el pre zarpe **generan tickets automáticos** igual que la
  embarcación original. En la app, Tickets tiene filtro de **Origen** por pauta (todas, Original, Seguridad,
  Habitabilidad) y **Tipo de informe** (Inicial, Consecutiva, Pre zarpe).
- **La pauta y el tipo de informe no están en `tickets`**: se sacan de la inspección que lo originó
  (`tickets.inspeccion_id` → `actividades.formato_informe` / `es_pre_zarpe`). Así lo hace la app
  (join `actividades!inner`). Tickets de AST y solicitudes no tienen pauta.
- Criticidad `Importante` de las pautas equivale a **Alto** en la escala de tickets (Bajo/Medio/Alto/Intolerable).

**Qué se pide.** Mantener la separación por tipo y permitir **desglosar Embarcación por pauta** (y filtrar por tipo de
informe), igual que en la app. Cada ticket debe mostrar su origen (punto 0.2). Recomendación: filtro en el explorador
+ desglose en la tabla por tipo; la tarjeta queda como está.

---

## 6. Transversal: criticidad Importante, NO APLICA y puerto_abierto

Hacerlo junto con las tarjetas 2 y 3, porque toca los mismos archivos. Detalle con líneas en
[PENDIENTES_DASHBOARD §7](PENDIENTES_DASHBOARD.md#7-pre-zarpe-y-pautas-de-embarcación-2026-12-08).
- **`Importante`** (nuevo valor del enum `nivel_criticidad`): orden y color. `dashboard.service.ts` (~981) ordena
  `{ Intolerable: 0, Moderado: 1, Tolerable: 2 }` y deja Importante al final; faltan colores en `themeTokens.ts`,
  `charts/chart.constants.ts`, `InspeccionDetallePanel.tsx`, `DashboardView.design.tsx`. Orden: Intolerable >
  Importante > Moderado > Tolerable.
- **`estado_faena = 'NO APLICA'`** (puerto cerrado): mostrarlo como tal, no como habilitada ni suspendida.
- **`puerto_abierto` viene mal en datos viejos**: hasta el 2026-12-08 la app lo guardaba en `false` por un error
  (872 de 905 de buceo, 87 de 92 de embarcación). No usarlo para contar puertos cerrados antes de esa fecha.

---

## 7. Informes: agregar todo, anual y ocultar el reporte antiguo

**Criterio de Mati (2026-12-11): "ponerle todo nomás al informe, luego mi tía deja lo que quiere".** El editor del
informe ya tiene bloques que se activan y desactivan (`semanal.config.ts`, `bloques`). Todo lo nuevo entra como
**bloque más, activado por defecto**, y la tía apaga lo que no quiera. No decidir por ella qué sobra.

### 7.1 Actualizar el informe semanal/mensual con todo lo nuevo
Revisar cada bloque existente y agregar los que falten, con los mismos datos y reglas que las tarjetas:
- **Turnos** desde la tabla `turnos` (punto 1), ya no a mano.
- **Inspecciones de buceo** y **de embarcación por separado**, embarcación desglosada en sus 3 pautas con su
  resultado (punto 3). **Pre zarpe** aparte (punto 4).
- **Tickets** por tipo y embarcación por pauta (punto 5).
- **Criticidad** con la regla del punto 0.1 (también en `get_reporte_resumen`), `Importante` y `NO APLICA` (punto 6).
- **Inmersiones** en la categoría "2.1 Inmersiones", si hay datos (punto 8).
- Que cada cifra del informe cuadre con la tarjeta equivalente del dashboard para el mismo período y filtros.
- Revisar también que los módulos ya existentes del informe (AST, registro de actividad, suspensiones, profesionales)
  sigan correctos con los datos nuevos (pautas y pre zarpe no deben colarse donde no corresponden).

### 7.2 Habilitar el informe anual (igual que el mensual)
Hoy `InformesView.tsx` usa el editor Typst solo para semanal y mensual (`esSemanal = kind === 'semanal' || kind ===
'mensual'`); **trimestral y anual siguen con el formato fijo antiguo** (`InformeEjecutivoPdf`).
- El **anual** y el **trimestral** (decidido por Mati, 2026-12-11) pasan al mismo informe que el mensual (portada,
  índice, bloques), con su período y el título cambiado ("Informe trimestral", "Informe anual"). Revisar los textos
  que dicen "mensual" o "mes" dentro del informe. Cada tipo guarda su propia selección de bloques (7.4).
- Por ahora el anual es **solo el mensual con otro título**: configuraciones o bloques propios del anual quedan para
  después (7.5).
- Ojo con el volumen: un año entero son muchas más filas (tablas por inspección, fotos); revisar que las consultas no
  choquen con el largo de URL o el límite de filas de Supabase (consultar en lotes, como la app con tickets).

### 7.3 Ocultar el "Reporte de Actividades" antiguo
En el menú lateral (`src/components/layout/Sidebar.tsx`) siguen "Reporte de Actividades" (`/reporte-semanal`) y
"Diseñador PDF", del flujo configurable viejo que convivía con Informes (decisión del 2026-11-15). **Ahora se usa solo
Informes.**
- **Ocultar** "Reporte de Actividades" y **"Diseñador PDF"** del menú (decidido por Mati, 2026-12-11). No borrar el
  código todavía.
- Ojo: `InformesView` importa `PeriodSelector` desde `modules/reporte-semanal/components/`; ocultar la ruta no debe
  romper eso.

### 7.4 Que se guarde lo que la tía deja en cada informe
Hoy la selección de bloques **sí se guarda, pero solo en el navegador** (`localStorage`: `jf-informe-semanal-plantilla`
y `jf-informe-mensual-plantilla` en `semanal.config.ts`; también los textos y los turnos a mano). Si cambia de
computador o de navegador, o se borran los datos del navegador, la pierde.
- Debe quedar **guardada de verdad**: una plantilla por tipo de informe (semanal, mensual, trimestral, anual), y
  **por cuenta de usuario** (decidido por Mati, 2026-12-11: cada usuario guarda la suya; hoy solo la tía usa el
  informe). Eso es una tabla nueva en Supabase con RLS (cada usuario lee y escribe solo las suyas): **propón el script
  y pide OK a Mati antes de aplicarlo**.
- Al pasar a la base, importar la plantilla que ya tenga guardada en su navegador, para que no tenga que rehacerla.
- **Bloques nuevos con una plantilla ya guardada:** deben aparecer activados y marcados como "Nuevo", para que la tía
  los vea y decida; no quedar escondidos porque su plantilla vieja no los conocía.

### 7.5 Anual con configuraciones o bloques propios — **a conversar, no hacer**
Mati quiere que el anual tenga más adelante configuraciones o módulos propios (comparación entre meses, tendencias,
resumen del año…). **Es un tema a desarrollar en una conversación aparte, en profundidad, para dejarlo perfecto.** No
implementar nada de esto ahora; si al trabajar los informes surgen ideas, anótalas aquí como propuesta.

---

## 8. Registro de inmersiones

Módulo de la app desde 2026-11-18 (AquaChile). Ya anotado en
[PENDIENTES_DASHBOARD §5](PENDIENTES_DASHBOARD.md#5-registro-de-inmersiones-2026-11-18): profundidad por
buzo/centro/contratista, excesos, tiempos, evidencia. Revisar primero si ya hay datos reales en
`registros_inmersion` antes de diseñar. Va como tarjeta y como bloque del informe (punto 7.1).

---

## 9. Programa de trabajo (cronograma) — todavía no

**No hacer aún.** El módulo se sigue ajustando en la app. Cuando esté cerrado se avisará; el plan para el dashboard
ya está en `jf_innova_app/docs/planificacion/02_en_progreso/cronograma/DASHBOARD.md`.

---

## Otros avisos

- ~~Migración sin commit `20261201_fusion_embarcaciones_mismo_servicio.sql`~~: aplicada el 2026-12-01 (verificado
  2026-12-11: las 3 embarcaciones duplicadas ya no existen, 24 respaldos en `respaldo_cambios`); va en el commit.
- ~~`PENDIENTES_FLUTTER.md` desactualizado~~: corregido 2026-12-11.
- ~~"Naviera"~~: el dashboard no lo usa en ninguna parte (revisado 2026-12-11).
- Toda escritura en Supabase (funciones, migraciones, RLS) necesita el OK de Mati antes de aplicarse.
