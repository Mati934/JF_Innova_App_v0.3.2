-- =============================================================================
-- PROGRAMA DE TRABAJO v4: días que corresponden en una actividad diaria  ·  2026-12-11
-- Agrega cronograma_tareas.dias_semana (5 = lunes a viernes, 6 = lunes a
-- sábado, 7 = todos los días; NULL = lunes a viernes). La app sigue una
-- actividad Diaria por día ("Hoy 0/1", "14 de 22 días") y la cuenta en el %
-- según los días hechos ÷ los días que corresponden. Anota el cambio en el
-- historial. Requiere v3 aplicada. Ejecutar MANUALMENTE. Reejecutable: sí.
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA ------------------------------------------------------------
-- Esperado: 0 filas la primera vez (la columna no existe).
SELECT column_name FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
  AND column_name = 'dias_semana';
-- Esperado: true (v3 aplicada: el diff del historial ya incluye frecuencia).
SELECT position('frecuencia' IN pg_get_functiondef('public.cronograma_log_tarea'::regproc)) > 0 AS v3_ok;

-- 1. CAMBIO ------------------------------------------------------------------
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                 WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
                   AND column_name = 'frecuencia') THEN
    RAISE EXCEPTION 'CRONO_V4_SIN_V3: falta aplicar supabase_migration_cronograma_programas_v3.sql';
  END IF;
END $$;

ALTER TABLE public.cronograma_tareas
  ADD COLUMN IF NOT EXISTS dias_semana smallint;

ALTER TABLE public.cronograma_tareas DROP CONSTRAINT IF EXISTS cronograma_tareas_dias_semana_chk;
ALTER TABLE public.cronograma_tareas ADD CONSTRAINT cronograma_tareas_dias_semana_chk CHECK (
  dias_semana IS NULL OR dias_semana IN (5, 6, 7)
);

-- Historial: igual que v3, más 'dias_semana' en el diff.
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
    'frecuencia', 'dias_semana']);
  IF d <> '{}'::jsonb THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
    VALUES (NEW.cronograma_id, NEW.id, 'ACTIVIDAD_MODIFICADA',
            jsonb_build_object('actividad', NEW.nombre, 'campos', d));
  END IF;
  RETURN NEW;
END $$;

COMMIT;

-- 2. VERIFICAR (SOLO LECTURA) -------------------------------------------------
-- Esperado: 1 fila (dias_semana, smallint).
SELECT column_name, data_type FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
  AND column_name = 'dias_semana';
-- Esperado: 1 fila.
SELECT conname FROM pg_constraint WHERE conname = 'cronograma_tareas_dias_semana_chk';
-- Esperado: true.
SELECT position('dias_semana' IN pg_get_functiondef('public.cronograma_log_tarea'::regproc)) > 0 AS historial_ok;
