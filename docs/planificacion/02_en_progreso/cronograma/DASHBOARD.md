# Cronograma en el dashboard web

> **Para qué es:** Qué debe mostrar el dashboard (`../jf_innova_web/dashboard-jfinnova`) sobre los cronogramas y
> el seguimiento de cómo va, siguiendo el patrón de Tickets (`src/modules/dashboard/components/tickets/`).

Estado (2026-12-07): **no iniciado**. Depende de las fases 1 a 3 de [PLAN.md](PLAN.md) (tablas y datos reales).

## 1. Qué mostrar

### Tarjeta "Cronograma" (como `TicketsCard.tsx`)

- % de cumplimiento del mes actual y del año (realizado ÷ programado, con tope de 100% por tarea).
- Programadas, realizadas, pendientes y atrasadas del mes.
- Filtro por cliente, programa y empresa que lo ve.

### Vistas al abrir la tarjeta (como `TicketsResumenPanel`, `TicketsCharts`, `TicketsListadoPanel`)

1. **Resumen anual por cliente**: matriz tarea × mes con programado y realizado (la misma forma del Excel), con
   color por cumplimiento.
2. **Gráfico mensual**: programado vs realizado por mes.
3. **Cumplimiento por cliente** (ranking) y **por auditor** (cuántos cumplimientos registró).
4. **Tareas atrasadas**: meses vencidos sin cumplir.
5. **Listado de cumplimientos** con enlace al archivo o al registro del módulo (número de informe y PDF si lo tiene).
6. **Fuera de plazo**: cumplidos después del mes, mostrados aparte para no ocultar el atraso.

### Carga del Excel desde el dashboard (solo admin)

- Mismo formato y misma plantilla que la app ([PLAN.md §4](PLAN.md#4-formato-del-excel-propuesta-se-cierra-al-ver-el-excel-real)).
- Lee el Excel en el navegador y llama a `cronograma_importar(cronograma_id, filas, solo_validar)`: primero con
  `solo_validar = true` para la vista previa y después para guardar. **No validar por su cuenta.**

## 2. Datos que usa

`cronogramas`, `cronograma_clientes`, `cronograma_tareas`, `cronograma_tarea_metas`, `cronograma_cumplimientos`,
`cronograma_importaciones` ([PLAN.md §7](PLAN.md#7-tablas-propuestas-supabase)). Si el cálculo se repite, una vista o
función de Supabase de cumplimiento por cronograma, tarea y mes, para que la app y el dashboard den el mismo %.

## 3. Seguimiento

| Fecha | Avance | Commit (`jf_innova_web`) |
|---|---|---|
| 2026-12-07 | Definido el alcance en este documento. | — |
