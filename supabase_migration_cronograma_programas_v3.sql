-- =============================================================================
-- PROGRAMA DE TRABAJO v3: frecuencia de cada actividad  ·  2026-12-09
-- Agrega cronograma_tareas.frecuencia (DIARIA, SEMANAL, QUINCENAL, MENSUAL,
-- BIMESTRAL, TRIMESTRAL, CUATRIMESTRAL, SEMESTRAL, ANUAL, UNICA; NULL = meses
-- puestos a mano). Es una etiqueta: las metas por mes siguen en
-- cronograma_tarea_metas (la app las genera desde la frecuencia). Así una
-- actividad diaria se ve como "Diaria" y no como "1 vez al mes".
-- También anota los cambios de frecuencia en el historial.
-- Requiere v1 y v2 aplicadas. Ejecutar MANUALMENTE. Reejecutable: sí.
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA ------------------------------------------------------------
-- Esperado: 0 filas la primera vez (la columna no existe).
SELECT column_name FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
  AND column_name = 'frecuencia';
-- Esperado: 1 fila (v2 aplicada: el diff del historial ya incluye tarea_padre_id).
SELECT position('tarea_padre_id' IN pg_get_functiondef('public.cronograma_log_tarea'::regproc)) > 0 AS v2_ok;

-- 1. CAMBIO ------------------------------------------------------------------
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                 WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
                   AND column_name = 'tarea_padre_id') THEN
    RAISE EXCEPTION 'CRONO_V3_SIN_V2: falta aplicar supabase_migration_cronograma_programas_v2.sql';
  END IF;
END $$;

ALTER TABLE public.cronograma_tareas
  ADD COLUMN IF NOT EXISTS frecuencia text;

ALTER TABLE public.cronograma_tareas DROP CONSTRAINT IF EXISTS cronograma_tareas_frecuencia_chk;
ALTER TABLE public.cronograma_tareas ADD CONSTRAINT cronograma_tareas_frecuencia_chk CHECK (
  frecuencia IS NULL OR frecuencia IN ('DIARIA', 'SEMANAL', 'QUINCENAL', 'MENSUAL', 'BIMESTRAL',
    'TRIMESTRAL', 'CUATRIMESTRAL', 'SEMESTRAL', 'ANUAL', 'UNICA')
);

-- Historial: igual que v2, más 'frecuencia' en el diff.
CREATE OR REPLACE FUNCTION public.cronograma_log_tarea()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE d jsonb;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.origen = 'MANUAL' THEN
      INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
      VALUES (NEW.cronograma_id, NEW.id, 'ACTIVIDAD_AGREGADA', jsonb_build_object('actividad', NEW.nombre));
    END IF;
    RETURN NEW;
  END IF;
  IF NEW.eliminado AND NOT OLD.eliminado THEN
    -- No se anota una por una: (a) las que reemplaza una carga de Excel recién
    -- hecha (queda EXCEL_CARGADO con reemplazo = true); (b) las recién creadas
    -- por una carga de Excel que falló (la app las elimina al deshacer).
    IF NOT EXISTS (SELECT 1 FROM public.cronograma_importaciones i
                   WHERE i.cronograma_id = NEW.cronograma_id
                     AND i.reemplazo
                     AND i.created_at > now() - interval '5 minutes')
       AND NOT (OLD.origen = 'EXCEL' AND OLD.created_at > now() - interval '10 minutes') THEN
      INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
      VALUES (NEW.cronograma_id, NEW.id, 'ACTIVIDAD_ELIMINADA', jsonb_build_object('actividad', NEW.nombre));
    END IF;
    RETURN NEW;
  END IF;
  d := public.cronograma_diff(to_jsonb(OLD), to_jsonb(NEW), ARRAY[
    'numero', 'nombre', 'tipo_actividad', 'tipo_cierre', 'modulo_key', 'responsable_texto',
    'expuestos', 'evidencia_esperada', 'fecha_programada', 'detalle', 'tarea_padre_id',
    'frecuencia']);
  IF d <> '{}'::jsonb THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
    VALUES (NEW.cronograma_id, NEW.id, 'ACTIVIDAD_MODIFICADA',
            jsonb_build_object('actividad', NEW.nombre, 'campos', d));
  END IF;
  RETURN NEW;
END $$;

COMMIT;

-- 2. VERIFICAR (SOLO LECTURA) -------------------------------------------------
-- Esperado: 1 fila (frecuencia, text).
SELECT column_name, data_type FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
  AND column_name = 'frecuencia';
-- Esperado: 1 fila.
SELECT conname FROM pg_constraint WHERE conname = 'cronograma_tareas_frecuencia_chk';
-- Esperado: true.
SELECT position('frecuencia' IN pg_get_functiondef('public.cronograma_log_tarea'::regproc)) > 0 AS historial_ok;
