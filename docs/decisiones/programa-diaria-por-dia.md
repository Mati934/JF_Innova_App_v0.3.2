# Programa de trabajo: lo diario se sigue por día y pesa 1 meta al mes en el %

- **Fecha:** 2026-12-11
- **Estado:** vigente
- **Fuente:** conversación con Mati (2026-12-11)

## Qué se decidió
- Una actividad **Diaria** se ve por día ("Hoy 0/1", "14 de 22 días") y en el % cuenta como 1 meta al mes,
  cumplida en proporción: días distintos con registro ÷ días que corresponden.
- Los días que corresponden se eligen por actividad: lunes a viernes (por defecto), lunes a sábado o todos los días
  (`cronograma_tareas.dias_semana`).
- **Semanal** y **Quincenal** cuentan 1 registro por tramo fijo del mes (1–7, 8–14, 15–21, 22–fin; 1–15, 16–fin).

## Por qué
- Antes una diaria pedía 1 registro al mes y quedaba cumplida todo el mes: no reflejaba lo que se hace cada día.
- Si cada día fuera una meta, una sola diaria pesaría ~22 veces más que una mensual y dominaría el %
  (Σ realizado ÷ Σ planificado).
- Tramos fijos en vez de semanas de calendario: siempre son 4 (calzan con las 4 metas guardadas) y cada tramo tiene
  al menos 7 días, así una actividad de cada lunes cae en todos.

## Alternativas
- Cada día una meta del %: descartada por el peso (arriba).
- Dejar "1 revisión al mes" y solo explicarlo mejor: descartada por Mati.
- Días fijos para todos (L a V): descartada; hay faenas con turnos continuos.

## Consecuencias
- Las metas guardadas no cambian (Diaria sigue con 1 por mes); el cálculo está en la app (`TareaPrograma.realEn`).
- Feriados no se descuentan. Un registro atrasado de un mes pasado cuenta con el día en que se hizo.
- Columna en `supabase_migration_cronograma_programas_v4.sql` (aplicada 2026-12-11).
