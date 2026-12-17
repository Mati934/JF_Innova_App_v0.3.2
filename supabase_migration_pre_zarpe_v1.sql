-- =============================================================================
-- PRE ZARPE EN INSPECCIONES  ·  2026-12-08
-- Agrega a `actividades`:
--   - es_pre_zarpe: el informe es de pre zarpe (sin centro, servicio siempre
--     habilitado). Inicial / consecutiva siguen en numero_seguimiento.
--   - area_id: área elegida al comenzar. Hasta ahora el área salía del centro;
--     un pre zarpe no tiene centro y la perdería.
-- Solo agrega columnas que aceptan nulo o tienen valor por defecto: no cambia filas, triggers ni RLS.
-- La app (DB local v71) envía es_pre_zarpe solo cuando es true y area_id solo si no es nulo. Hay que
-- aplicarla ANTES de publicar la app.
-- Ejecutar MANUALMENTE. Reejecutable: si (IF NOT EXISTS).
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA
-- Esperado: 0 filas (las columnas aún no existen).
select column_name from information_schema.columns
where table_schema = 'public' and table_name = 'actividades'
  and column_name in ('es_pre_zarpe', 'area_id');

-- 1. CAMBIO
BEGIN;

ALTER TABLE public.actividades
  ADD COLUMN IF NOT EXISTS es_pre_zarpe boolean NOT NULL DEFAULT false;

ALTER TABLE public.actividades
  ADD COLUMN IF NOT EXISTS area_id uuid NULL REFERENCES public.areas(id);

COMMENT ON COLUMN public.actividades.es_pre_zarpe IS
  'Informe de pre zarpe (sin centro, servicio siempre habilitado). 2026-12-08';
COMMENT ON COLUMN public.actividades.area_id IS
  'Área elegida al comenzar. Si hay centro, coincide con centros.area_id. 2026-12-08';

CREATE INDEX IF NOT EXISTS idx_actividades_area_id
  ON public.actividades(area_id) WHERE area_id IS NOT NULL;

COMMIT;

-- 2. SOLO LECTURA
-- Esperado: es_pre_zarpe boolean NO false · area_id uuid YES null.
select column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'actividades'
  and column_name in ('es_pre_zarpe', 'area_id');
-- Esperado: 0 (ninguna fila existente queda como pre zarpe).
select count(*) from public.actividades where es_pre_zarpe;
