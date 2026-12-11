# Pendientes del dashboard (jf_innova_web)

> Cambios que hay que hacer en el **dashboard web** a raíz de decisiones o hallazgos de la app.
> Proyecto: `C:\src\Proyectos\jf_innova_web\dashboard-jfinnova` (React + Vite + Supabase, repo aparte).
> El dashboard tiene su propio plan (`dashboard-jfinnova/TASKS.md`) y su propia lista de pendientes hacia la app
> (`jf_innova_web/PENDIENTES_FLUTTER.md`). Este archivo es lo contrario: **lo que la app le pide al dashboard**.

## Cómo usar este archivo

- Un pendiente por sección: **por qué**, **dónde** (archivo y línea del dashboard), **qué cambiar**, **estado**.
- El análisis largo vive en su documento de planificación; aquí solo va el enlace.
- Al terminar un cambio en el dashboard: marcar `[x]`, anotar la fecha y el commit del repo `jf_innova_web`.

| # | Pendiente | Origen | Estado |
|---|---|---|---|
| 1 | [Criticidad: usar la registrada y no la fija](#1-criticidad-usar-la-registrada-y-no-la-fija) | [CRITICIDAD_BACKLOG.md](CRITICIDAD_BACKLOG.md) | Decidido 2026-12-11: arreglar (ver encargo §0.1) |
| 2 | [Filtro de criticidad con un nivel que no existe](#2-filtro-de-criticidad-con-un-nivel-que-no-existe) | Revisión 2026-11-08 | Ya no aplica (2026-12-08) |
| 3 | [Informes semanal y mensual (reunión 29-10)](#3-informes-semanal-y-mensual-reunión-29-10) | [Reunión 29-10-2026](../../1.%20Cosas/REUNIONES/REUNION-29-10-2026.md) | En lista |
| 4 | [Compresores (si se implementa la propuesta)](#4-compresores-si-se-implementa-la-propuesta) | [PROPUESTA_COMPRESORES.md](PROPUESTA_COMPRESORES.md) | Depende de la propuesta |
| 6 | [Cronograma: tarjeta, vistas y carga de Excel](#6-cronograma-2026-12-07) | [cronograma/DASHBOARD.md](../02_en_progreso/cronograma/DASHBOARD.md) | Depende de las fases 1-3 |
| 7 | [Pre zarpe y pautas de embarcación](#7-pre-zarpe-y-pautas-de-embarcación-2026-12-08) | [embarcaciones/README.md](../02_en_progreso/embarcaciones/README.md) | Listo para hacer |

> **2026-12-11:** encargo por tarjeta para el Claude del dashboard (turno, buceo, embarcación con 3 pautas, pre zarpe,
> tickets…): [ENCARGO_DASHBOARD_TARJETAS.md](ENCARGO_DASHBOARD_TARJETAS.md).

---

## 1. Criticidad: usar la registrada y no la fija

**Por qué:** el dashboard muestra `formulario_items.criticidad` (la fija de la pregunta), pero el PDF, los tickets y
`nc_hallazgos` usan `inspeccion_respuestas.criticidad_registrada` (la que quedó en la inspección). En 852 de 1.123 NC
desde el 2026-03-29 son distintas: el mismo hallazgo dice "Moderado" en el PDF e "Intolerable" en el dashboard.
Esto explica los "demasiados Intolerables".

**Dónde (revisado el 2026-11-08, commit `4930d6c` de `jf_innova_web`):**

| Archivo | Línea aprox. | Qué hace hoy |
|---|---:|---|
| `src/services/dashboard.service.ts` | 322 | `select` de respuestas trae `formulario_items(criticidad)` y no `criticidad_registrada`. |
| `src/services/dashboard.service.ts` | 513 / 573 | Lista de NC por pregunta: `criticidad: fi?.criticidad`. |
| `src/services/dashboard.service.ts` | 648 / 746 | Detalle por inspección: criticidad de la pregunta. |
| `src/services/dashboard.service.ts` | 685 | Los 5 checks críticos de buceo (`BUCEO_VERIFICATION_ITEMS`) van fijos como "Intolerable". Correcto por negocio; solo dejarlo documentado. |
| `src/services/metrics.calc.ts` | 82 | Top 5 de No Cumple: `fi?.criticidad`. |
| `supabase/migrations/20260713_fix_reporte_resumen_end_date_inclusive.sql` | 356 | Función `get_reporte_resumen` (informes): `fi.criticidad::text`. **Está así en la base real.** |

**Qué cambiar (cuando se decida):**

- [ ] Traer `criticidad_registrada` en los `select` de respuestas y usarla en lugar de `fi.criticidad`.
- [ ] Si `criticidad_registrada` es NULL o la respuesta es anterior al 2026-03-29, usar la fija como respaldo
      (o `criticidad_base`, cuando exista).
- [ ] Nueva versión de `get_reporte_resumen` con el mismo criterio (migración nueva, no editar la existente).
- [ ] Top de NC agrupado por pregunta: decidir si muestra la criticidad de la pregunta (sirve para ordenar) o la
      más frecuente registrada. Sugerencia: mostrar la de la pregunta con el rótulo "criticidad de la pregunta".

**Decisión pendiente:** qué mostrar para el pasado, "como se registró" o "con la regla nueva". Ver
[CRITICIDAD_BACKLOG.md §3.3](CRITICIDAD_BACKLOG.md#33-qué-muestra-el-dashboard).

## 2. Filtro de criticidad con un nivel que no existe

- **Dónde:** `src/modules/dashboard/components/NcDetallePanel.tsx:14`:
  `['Tolerable', 'Moderado', 'Importante', 'Intolerable']`.
- "Importante" no existe en el enum `nivel_criticidad` de Supabase. Por eso el filtro nunca devuelve resultados.
- **2026-12-08: ya no aplica.** "Importante" se agregó al enum `nivel_criticidad` para las pautas de embarcación
  (ver §7); el filtro queda bien. Se deja el texto de abajo como historia.
- [ ] ~~Quitar "Importante".~~ Si se mezclan módulos con la escala de tickets, mapear con la equivalencia del
      [glosario](../../glosario.md) (Tolerable↔Bajo, Moderado↔Medio, Intolerable↔Alto).

## 3. Informes semanal y mensual (reunión 29-10)

Los puntos de formato, estructura, nombres (Puerto Cisnes, Puerto Natales, Auditor), tarjetas y gráficos están en la
[Parte 2 de la reunión 29-10-2026](../../1.%20Cosas/REUNIONES/REUNION-29-10-2026.md#1-dashboard-e-informes-ejecutivos-1).
No se copian aquí para no duplicar: al empezar ese trabajo, pasarlos a `dashboard-jfinnova/TASKS.md`.

## 4. Compresores (si se implementa la propuesta)

- Hoy el dashboard no usa compresores: no aparecen en `src/` ni en vistas o funciones de Supabase (revisado el 2026-11-08).
- Si se implementa [PROPUESTA_COMPRESORES.md](PROPUESTA_COMPRESORES.md): buscar `compresor_` en `src/` antes de la
  fase 5 (borrar columnas), y evaluar un indicador "faenas con compresor vencido".

## 5. Registro de inmersiones (2026-11-18)

- **Por qué:** módulo nuevo con datos estructurados por buzo e inmersión, pensado para medir exposición.
- **Dónde:** tablas `registros_inmersion`, `registro_inmersion_buzos`, `registro_inmersion_inmersiones`,
  `registro_inmersion_fotos` (ver [plan §4](../02_en_progreso/PLAN_REGISTRO_INMERSIONES.md#4-datos-para-el-dashboard-qué-permite-medir)).
- **Qué cambiar:** métricas de profundidad por buzo/centro/contratista/mes, excesos (`excede_autorizada`, y
  cuántos marcó el auditor con `marcado_rojo`), tiempo de inmersión, buzo de emergencia, % de evidencia,
  inspecciones de buceo sin registro y uso del aviso (`origen`). Leer como admin (RLS `admin_select`).
- **Estado:** [ ] pendiente; requiere ejecutar la migración y que haya datos.

## 6. Cronograma (2026-12-07)

- **Por qué:** el cumplimiento de los programas de trabajo se ve en la app y, más completo, en el dashboard; el admin
  también carga el Excel desde el dashboard.
- **Qué y dónde:** todo en [cronograma/DASHBOARD.md](../02_en_progreso/cronograma/DASHBOARD.md), con su tabla de
  seguimiento.
- **Estado:** [ ] pendiente; requiere las tablas nuevas y datos reales.

## 7. Pre zarpe y pautas de embarcación (2026-12-08)

- **Por qué:** la app agregó el informe **pre zarpe** (sin centro) y las pautas **Seguridad** y **Habitabilidad**
  con resultado ponderado y criticidad `Importante`. Detalle: [embarcaciones](../02_en_progreso/embarcaciones/README.md),
  [PESOS_Y_RESULTADO](../02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md).
- **Datos nuevos en `actividades`:** `es_pre_zarpe` (bool), `area_id` (área cuando no hay centro), `formato_informe`
  `SEGURIDAD` / `HABITABILIDAD`; `estado_faena` puede valer `CUMPLE CONFORME`, `CUMPLE CON OBSERVACIONES`, `NO CUMPLE`
  (pautas) o `HABILITADA` (pre zarpe).
- **Qué cambiar:**
  - [ ] Pre zarpe: no contarlo como consecutiva (`numero_seguimiento` es 0) y mostrarlo aparte; el área sale de
        `actividades.area_id` cuando `centro_id` es NULL (hoy se filtra el área por el centro).
  - [ ] Resultados de pauta: etiqueta y color en paneles e informes; `esSuspendida` no debe tratar `NO CUMPLE` como
        suspensión de buceo (las pautas son de embarcación).
  - [ ] Criticidad `Importante`: orden y color. `src/services/dashboard.service.ts:981` ordena
        `{ Intolerable: 0, Moderado: 1, Tolerable: 2 }` (Importante cae al final); faltan colores en
        `src/context/themeTokens.ts`, `charts/chart.constants.ts`, `InspeccionDetallePanel.tsx` y
        `DashboardView.design.tsx`. En tickets equivale a **Alto**.
  - [ ] Separar por pauta (Original / Seguridad / Habitabilidad) donde se agrupa por tipo de inspección.
  - [ ] `estado_faena = 'NO APLICA'` (puerto cerrado, desde 2026-12-08): mostrarlo como tal, no como habilitada.
        `esSuspendida` ya lo trata como no suspendida (solo cuenta `SUSPENDIDA`).
- **Estado:** listo para hacer.
