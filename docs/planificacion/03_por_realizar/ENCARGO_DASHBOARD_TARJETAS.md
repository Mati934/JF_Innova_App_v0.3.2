# Encargo para el dashboard: tarjetas nuevas y actualizadas (2026-12-11)

> **Para:** Claude del proyecto `C:\src\Proyectos\jf_innova_web\dashboard-jfinnova`.
> **De:** la app JF Innova (Flutter), repo `C:\src\Proyectos\jf_innova_app`.
> Resume lo que cambió en la app desde el módulo **Turno** (2026-11-24) hasta hoy y lo que eso le pide al dashboard.
> No es una especificación cerrada: **analiza cada punto contra el código y la base real** y propón cómo hacerlo
> antes de implementar. Donde hay una recomendación, es eso, una recomendación.

## Cómo usar este archivo

- **Se trabaja de a una tarjeta por vez** (Mati lo quiere así). Empieza por la que te pida; cada sección se puede
  leer sola.
- Por cada tarjeta: (1) revisa qué hay hoy en `src/` y en Supabase (solo lectura), (2) propone el diseño y los
  datos a Mati, (3) implementa, (4) marca el estado en la tabla de abajo con fecha y commit.
- Fuente de verdad de los datos: el código de la app y las migraciones `supabase_*.sql` de su raíz. Un script en el
  repo **no prueba** que esté aplicado: confirma en la base.
- Detalle extra de cada tema en el repo de la app (rutas abajo). Los pendientes viejos siguen en
  [PENDIENTES_DASHBOARD.md](PENDIENTES_DASHBOARD.md); aquí se citan para no repetirlos.

| # | Tarjeta / tema | Prioridad | Estado |
|---|---|---|---|
| 1 | [Turno (en turno ahora + tabla de informes)](#1-turno) | Alta | Pendiente |
| 2 | [Inspecciones de buceo (sola)](#2-inspecciones-de-buceo-tarjeta-sola) | Alta | Pendiente |
| 3 | [Inspecciones de embarcación (3 pautas)](#3-inspecciones-de-embarcación-3-pautas) | Alta | Pendiente |
| 4 | [Pre zarpe](#4-pre-zarpe) | Media | Pendiente |
| 5 | [Tickets](#5-tickets) | Media | Pendiente |
| 6 | [Transversal: criticidad Importante, NO APLICA y puerto_abierto](#6-transversal-criticidad-importante-no-aplica-y-puerto_abierto) | Hacer junto con 2-3 | Pendiente |
| 7 | [Registro de inmersiones](#7-registro-de-inmersiones) | Baja | Pendiente |
| 8 | [Programa de trabajo (cronograma)](#8-programa-de-trabajo-cronograma--todavía-no) | **Todavía no** | En espera |

---

## 1. Turno

**Qué pasó en la app.** Módulo nuevo `TURNO` (AquaChile y Servimaf, desde 2026-11-24): el auditor registra su
ingreso (área obligatoria, centro opcional), ve su turno activo y confirma la salida con la fecha real. Hoy el
dashboard tiene la tabla "Turnos" del informe semanal **cargada a mano** (editor con localStorage,
`src/modules/informes/semanal/TurnosEditor.tsx`, `KEY_TURNOS` en `semanal.config.ts`). Ya no hace falta: los datos
están en la base.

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
2. **Tabla "Turnos" del informe semanal/mensual leída desde `turnos`** en vez del editor a mano. Mapeo propuesto
   (PLAN_TURNO §6): `auditor` ← `usuarios.nombre_completo`, `zona` ← nombre del área (mismo mapeo de hoy:
   `AYSEN` → "Puerto Aysén"…), `ingreso` ← `ingreso_fecha`, `egreso` ← `egreso_fecha` (activo: vacío o estimado).
   Las jornadas sin actividad se siguen calculando como hoy (días del turno sin inspecciones, AST ni registro).
3. Decidir con Mati qué pasa con los turnos ya anotados a mano en el editor (¿se quita el editor o queda para
   corregir?). Recomendación: leer de la base y dejar el editor solo para **corregir/agregar** filas, porque hay
   turnos anteriores al 2026-11-24 que no están en la base.

**Al validar:** un turno vencido sale distinto de uno activo; un auditor con dos turnos en el período sale dos veces.

---

## 2. Inspecciones de buceo (tarjeta sola)

**Qué pasó.** Hoy la tarjeta "Inspecciones" (y "Cumplimiento General", "No Cumplimientos") mezcla Buceo y
Embarcación (`DashboardView.tsx`, ~líneas 213-350). Con las pautas nuevas de embarcación (punto 3) ya no tiene sentido
mezclarlas: **la idea es dejar Buceo en su propia tarjeta**.

**Datos.** `actividades.tipo_actividad = 'INSPECCION_BUCEO'`. Iniciales/consecutivas por `numero_seguimiento`
(0 / >0). Suspensión por `estado_faena`.

**Qué cambia para buceo (además de separarla):**
- **Pre zarpe** también existe en buceo (`es_pre_zarpe = true`, `numero_seguimiento = 0`): no contarlo como inicial
  sin más. Ver punto 4.
- `estado_faena = 'NO APLICA'` (puerto cerrado, desde 2026-12-08). Ver punto 6.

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
  cuántas, resultado de cada una y sus No cumple.
- **No sumar ni promediar** el cumplimiento entre pautas: son escalas distintas (la Original no usa resultado
  ponderado). Recomendación: una tarjeta Embarcación con 3 filas o segmentos, en vez de 3 tarjetas, para no llenar
  la pantalla; pero analízalo y propón.
- `esSuspendida` no debe tratar `NO CUMPLE` como suspensión (eso es de buceo).
- Donde hoy se agrupa por tipo de inspección (explorador, tablas, informes), separar por pauta.
- Que el informe semanal/mensual también distinga las pautas (proponer cómo).

---

## 4. Pre zarpe

**Qué pasó (2026-12-08).** Tercer tipo de informe junto a Inicial y Consecutiva, en buceo **y** embarcación.
- `actividades.es_pre_zarpe = true`, `numero_seguimiento = 0`.
- **Sin centro** (`centro_id` null). El área está en `actividades.area_id` (columna nueva). Hoy el dashboard saca el
  área desde el centro: un pre zarpe quedaría sin área.
- El servicio queda siempre "Servicio Habilitado"; `estado_faena = 'HABILITADA'` (o `NO APLICA` con puerto cerrado).
- Decisión de por qué es columna propia: `jf_innova_app/docs/decisiones/pre-zarpe-columna-propia.md`.

**Qué se pide.** No contarlo como inicial ni consecutiva; mostrarlo aparte (contador "Pre zarpe" en las tarjetas de
buceo y embarcación, y en el explorador/historial). Área desde `area_id` cuando no hay centro.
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

**Qué se pide.** Mantener la separación por tipo y permitir **desglosar Embarcación por pauta** (y opcionalmente
filtrar por tipo de informe), igual que en la app. Analizar si conviene en la tarjeta, en el explorador o solo como
filtro. Recomendación: filtro en el explorador + desglose en la tabla por tipo; la tarjeta queda como está.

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
- Pendiente viejo relacionado: criticidad registrada vs. fija ([§1](PENDIENTES_DASHBOARD.md#1-criticidad-usar-la-registrada-y-no-la-fija)).
  En las pautas nuevas son iguales (criticidad fija), así que no cambia nada para ellas.

---

## 7. Registro de inmersiones

Módulo de la app desde 2026-11-18 (AquaChile). Ya anotado en
[PENDIENTES_DASHBOARD §5](PENDIENTES_DASHBOARD.md#5-registro-de-inmersiones-2026-11-18): profundidad por
buzo/centro/contratista, excesos, tiempos, evidencia. Revisar primero si ya hay datos reales en
`registros_inmersion` antes de diseñar. El informe semanal tiene la categoría "2.1 Inmersiones" con una nota de
"no existe": se puede llenar con esto.

---

## 8. Programa de trabajo (cronograma) — todavía no

**No hacer aún.** El módulo se sigue ajustando en la app. Cuando esté cerrado se avisará; el plan para el dashboard
ya está en `jf_innova_app/docs/planificacion/02_en_progreso/cronograma/DASHBOARD.md`.

---

## Otros avisos

- En el repo del dashboard hay una migración **sin commit**: `supabase/migrations/20261201_fusion_embarcaciones_mismo_servicio.sql`.
  Revisar si se aplicó y commitearla o descartarla.
- `PENDIENTES_FLUTTER.md` (en `jf_innova_web/`) dice que turnos e inmersiones "no existen en la app": ya existen,
  actualizarlo.
- En la app "Naviera" ahora se llama **"Contratista"** (2026-12-08). Si el dashboard muestra "Naviera", alinearlo.
