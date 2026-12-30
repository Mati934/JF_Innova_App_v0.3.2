# Encargo para el dashboard: separar lo subsanado en ticket y en inspección (2026-12-17)

> **Para:** Claude del proyecto `C:\src\Proyectos\jf_innova_web\dashboard-jfinnova`.
> **De:** la app JF Innova (Flutter), repo `C:\src\Proyectos\jf_innova_app`.
> Desde 2026-12-17 un ticket de NC se puede subsanar **desde una nueva inspección**, no solo en el módulo Tickets.
> El dashboard tiene que mostrar las dos vías por separado. No es una especificación cerrada: **revisa cada punto
> contra el código y la base real** y propón el diseño a Mati antes de implementar. Se trabaja de a un punto por vez.

| # | Punto | Prioridad | Estado |
|---|---|---|---|
| 0 | [Mínimo obligatorio (publicar antes que la app)](#0-mínimo-obligatorio-publicar-antes-que-la-app) | **Bloqueante** | Código hecho 2026-12-17, rama `feat/tickets-subsanado-en-inspeccion` (sin publicar) |
| 1 | [Resumen de tickets: corregidas por vía](#1-resumen-de-tickets-corregidas-por-vía) | Alta | Pendiente (hoy solo un texto "· N en inspección") |
| 2 | [Explorador: filtro, columna y detalle](#2-explorador-filtro-columna-y-detalle) | Alta | Pendiente |
| 3 | [Profesionales: quién subsana en terreno](#3-profesionales-quién-subsana-en-terreno) | Media | Parcial (etapa nueva hecha) |
| 4 | [Tiempos de cierre por vía](#4-tiempos-de-cierre-por-vía) | Media | Pendiente |
| 5 | [Informes semanal, mensual y ejecutivo](#5-informes-semanal-mensual-y-ejecutivo) | Media | Pendiente |
| 6 | [Inspecciones: tickets que subsanó cada informe](#6-inspecciones-tickets-que-subsanó-cada-informe) | Baja | Pendiente |

## Cómo funciona en la app

- Si una pregunta de buceo o embarcación tiene un ticket abierto (NC por pregunta, misma empresa, tipo de inspección y
  embarcación) y en la nueva inspección **cumple con foto**, el sync:
  - marca **todos** los ítems del ticket `subsanado = true`, `subsanado_via = 'INSPECCION'`, con
    `subsanado_inspeccion_id` (la inspección) y `subsanado_respuesta_id`; la foto de subsanación es la de la pregunta;
  - inserta una fila por ítem en `ticket_item_subsanaciones` con `accion = 'SUBSANADO'`, `via = 'INSPECCION'`,
    `inspeccion_id`, `inspeccion_respuesta_id`;
  - deja el ticket en `FINALIZADO_PENDIENTE_REVISION` (no lo cierra: el admin aprueba o rechaza igual que siempre);
  - anota **una** fila en `ticket_historial_tomas` con `accion = 'SUBSANADO_EN_INSPECCION'` y el comentario
    "Verificado en terreno en el informe N° X: cumple.".
- `inspeccion_respuestas.subsana_ticket_id` guarda qué ticket quiso subsanar el auditor con esa respuesta.
- Subsanar o deshacer en el módulo Tickets deja `subsanado_via = 'TICKET'` (y borra la inspección del ítem).
- **Todo lo anterior a 2026-12-17 es `TICKET`** (default de la migración). No hay subsanaciones en inspección antes de
  esa fecha: no mostrar comparaciones históricas que sugieran lo contrario.
- Migración: `supabase_migration_tickets_subsanar_en_inspeccion_v1.sql` (raíz del repo de la app), **aplicada
  2026-12-17**. Decisión: `docs/decisiones/tickets-subsanar-en-inspeccion.md`. Ficha: `docs/modulos/tickets.md`.

| Columna | Valores | Qué significa |
|---|---|---|
| `ticket_items.subsanado_via` | `TICKET`, `INSPECCION` (check) | Cómo se subsanó el ítem (solo tiene sentido si `subsanado`). |
| `ticket_items.subsanado_inspeccion_id` | uuid → `actividades.id` | Inspección que lo subsanó. |
| `ticket_items.subsanado_respuesta_id` | uuid → `inspeccion_respuestas.id` | Pregunta que cumplió. |
| `ticket_item_subsanaciones.via` / `inspeccion_id` / `inspeccion_respuesta_id` | igual | Bitácora por ítem. |
| `ticket_historial_tomas.accion` | + `SUBSANADO_EN_INSPECCION` | Una por ticket, la hace el auditor. |
| `inspeccion_respuestas.subsana_ticket_id` | uuid → `tickets.id` | Intención del auditor (puede no haberse aplicado si el ticket ya estaba en revisión o cerrado). |

**Ojo con el doble conteo:** el mismo evento queda en el historial (1 fila por ticket, `SUBSANADO_EN_INSPECCION`) y en
la bitácora (N filas, `SUBSANADO` + `via = 'INSPECCION'`). Contar tickets desde el historial y observaciones desde
`ticket_items` o la bitácora, nunca sumar ambos.

## 0. Mínimo obligatorio (publicar antes que la app)

Hecho en la rama `feat/tickets-subsanado-en-inspeccion` del dashboard (2026-12-17). **Hay que publicarlo antes que la
versión nueva de la app**: `fetchActividad` lanza "Acción de ticket no soportada" ante una acción desconocida, así que el
primer `SUBSANADO_EN_INSPECCION` rompería el panel de Profesionales del dashboard publicado.

- `src/types/ticket.types.ts`: `SUBSANADO_EN_INSPECCION` en `TICKET_ACCION_LABELS` y `TICKET_ACCION_DESCRIPCIONES`;
  `TicketItemResumen.subsanado_via`.
- `src/services/tickets.service.ts`: `getItems` trae `subsanado_via`. La bitácora sigue como `SUBSANADO` (sin doble conteo).
- `src/services/tickets.calc.ts`: `resumirObservaciones` devuelve `subsanadasEnInspeccion`.
- `TicketsResumenPanel.tsx`: "· N en inspección" junto a "X de Y Observaciones corregidas".
- `TicketsProfesionalesPanel.tsx`: etapa "Subsanados en inspección". `semanal.model.ts`: `ROL_ACCION` → `resuelve`.
- Tests: `tickets.calc.test.ts` (conteo por vía, etapas 10 → 11).

## 1. Resumen de tickets: corregidas por vía

Hoy las barras "Por categoría" y "Más frecuentes" tienen dos tramos (Corregidas / Por corregir).
- Recomendación: partir "Corregidas" en **En ticket** y **En inspección** (mismo verde en dos tonos, o verde + tono
  azul de inspección) y sumar el tramo a la leyenda. Extender `CategoriaObservaciones` y `ObservacionFrecuente` con
  `subsanadasEnInspeccion`.
- Tarjeta KPI: "Corregidas en terreno: N (X % de las corregidas)" solo si N > 0; con N = 0 no mostrar nada (no un 0 %).
- Denominador: observaciones subsanadas, no el total.

## 2. Explorador: filtro, columna y detalle

- Filtro **"Subsanado por"**: Todos / Ticket / Inspección (por ítem; un ticket entra si alguno de sus ítems coincide).
- Listado: rótulo pequeño "En inspección" en los tickets cuyo último ítem subsanado tiene `subsanado_via = 'INSPECCION'`.
- Detalle: "Subsanado en inspección N° X" con fecha, auditor y enlace al PDF de esa inspección
  (`subsanado_inspeccion_id` → `actividades.numero_informe`, `pdf_url`). La foto de subsanación es la de la pregunta.
- El historial muestra la acción con su etiqueta y el comentario.

## 3. Profesionales: quién subsana en terreno

- Ya existe la etapa "Subsanados en inspección" (cuenta tickets desde el historial).
- Pendiente de decidir con Mati: en el perfil (detecta / resuelve / revisa) el auditor que subsana en terreno hoy suma
  a "resuelve". ¿Se quiere un perfil o columna aparte ("verifica en terreno")?
- Nota: si el ticket estaba tomado por un técnico, `tomado_por_id` sigue siendo el técnico; quien subsanó es el
  `usuario_id` de la fila `SUBSANADO_EN_INSPECCION`, no `tomado_por_id`.

## 4. Tiempos de cierre por vía

- Si el dashboard muestra mediana de días hasta subsanar o cerrar, calcularla también por vía (ticket vs. inspección).
  La de inspección depende de cuándo se vuelve a inspeccionar la embarcación, así que no es "más rápida" por diseño:
  mostrarla como dato, sin semáforo ni ranking.

## 5. Informes semanal, mensual y ejecutivo

- Una línea en la sección de tickets: "N tickets subsanados en terreno (verificados en una inspección), M en el módulo
  Tickets". Contar tickets con `SUBSANADO_EN_INSPECCION` en el período.
- En el ejecutivo, solo si N > 0.

## 6. Inspecciones: tickets que subsanó cada informe

- En el detalle de una inspección (si existe en el dashboard): "Subsanó N tickets" con sus códigos, desde
  `ticket_items.subsanado_inspeccion_id = actividad.id` (lo efectivo), no desde `subsana_ticket_id` (la intención).

## Consultas de referencia (solo lectura)

```sql
-- Ítems subsanados por vía
select subsanado_via, count(*) from ticket_items where subsanado group by 1;

-- Tickets subsanados en inspección en un período, con quién y en qué informe
select h.ticket_id, h.usuario_id, h.created_at, h.comentario
from ticket_historial_tomas h
where h.accion = 'SUBSANADO_EN_INSPECCION'
  and h.created_at >= :desde and h.created_at < :hasta;

-- Inspección que subsanó cada ticket
select distinct ti.ticket_id, a.numero_informe, a.pdf_url
from ticket_items ti join actividades a on a.id = ti.subsanado_inspeccion_id
where ti.subsanado_via = 'INSPECCION';
```
