# Pre zarpe se guarda en una columna propia (`es_pre_zarpe`)

- **Fecha:** 2026-12-08
- **Estado:** vigente (aprobado por Mati 2026-12-08)
- **Fuente:** conversación 2026-12-08, [carpeta embarcaciones](../planificacion/02_en_progreso/embarcaciones/README.md)

## Qué se decidió
El tipo de informe Pre zarpe se guarda en `actividades.es_pre_zarpe` (boolean). Inicial y Consecutiva siguen en
`numero_seguimiento` (0 / 1). El área elegida se guarda en `actividades.area_id`, porque un pre zarpe no tiene centro.

## Por qué
Historial (`history_card.dart`) y el dashboard leen `numero_seguimiento > 0` como "consecutiva". Usar
`numero_seguimiento = 2` habría mostrado los pre zarpe como consecutivas sin avisar.

## Alternativas
- `numero_seguimiento = 2`: sin migración, pero se confunde con consecutiva en todo lo que ya lo lee.
- Columna de texto `tipo_informe` (INICIAL / CONSECUTIVA / PRE_ZARPE): más limpia, pero duplica `numero_seguimiento`
  y obliga a migrar los datos y lo que ya lo lee.

## Consecuencias
- `supabase_migration_pre_zarpe_v1.sql` aplicada el 2026-12-08. `area_id` sube en toda inspección nueva;
  `es_pre_zarpe` solo cuando es true.
- El historial en línea y el dashboard tienen que leer `es_pre_zarpe` y `area_id` para mostrarlos bien (pendiente).
