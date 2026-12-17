-- =============================================================================
-- PROGRAMA DE TRABAJO v2: actividades agrupadas (grupo + subtareas)  ·  2026-12-07
-- Una fila del Excel con varias acciones (ej. medida de control de la IPER:
-- "Charla desplazamiento / Inspección calzado / Inspección orden y aseo") se
-- guarda como un GRUPO (es_grupo = true, sin metas ni cumplimientos propios) y
-- sus acciones como SUBTAREAS (tarea_padre_id = el grupo), cada una con su tipo,
-- destino, metas y cumplimientos. Un solo nivel: un grupo no tiene padre.
-- Requiere v1 aplicada. Ejecutar MANUALMENTE. Reejecutable: sí.
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA ------------------------------------------------------------
-- Esperado: 0 filas la primera vez (las columnas no existen).
SELECT column_name FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
  AND column_name IN ('es_grupo', 'tarea_padre_id');

-- 1. CAMBIO ------------------------------------------------------------------
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.tables
                 WHERE table_schema = 'public' AND table_name = 'cronograma_tareas') THEN
    RAISE EXCEPTION 'CRONO_V2_SIN_V1: falta aplicar supabase_migration_cronograma_programas_v1.sql';
  END IF;
END $$;

ALTER TABLE public.cronograma_tareas
  ADD COLUMN IF NOT EXISTS es_grupo boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS tarea_padre_id uuid REFERENCES public.cronograma_tareas(id);

-- Un solo nivel: un grupo no cuelga de otro, y nada cuelga de sí mismo.
ALTER TABLE public.cronograma_tareas DROP CONSTRAINT IF EXISTS cronograma_tareas_grupo_chk;
ALTER TABLE public.cronograma_tareas ADD CONSTRAINT cronograma_tareas_grupo_chk CHECK (
  (NOT es_grupo OR tarea_padre_id IS NULL)
  AND (tarea_padre_id IS NULL OR tarea_padre_id <> id)
);

CREATE INDEX IF NOT EXISTS idx_cronograma_tareas_padre
  ON public.cronograma_tareas (tarea_padre_id) WHERE tarea_padre_id IS NOT NULL;

-- El padre debe ser un grupo del mismo programa. Diferido (se revisa al final
-- de la transacción): la carga de Excel inserta grupo y subtareas en una sola
-- sentencia.
CREATE OR REPLACE FUNCTION public.cronograma_tarea_padre_valido()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.tarea_padre_id IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.cronograma_tareas p
       WHERE p.id = NEW.tarea_padre_id AND p.es_grupo
         AND p.cronograma_id = NEW.cronograma_id) THEN
    RAISE EXCEPTION 'CRONO_PADRE_INVALIDO: una subtarea debe pertenecer a un grupo del mismo programa';
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS trg_cronograma_tarea_padre ON public.cronograma_tareas;
CREATE CONSTRAINT TRIGGER trg_cronograma_tarea_padre
  AFTER INSERT OR UPDATE OF tarea_padre_id, cronograma_id ON public.cronograma_tareas
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION public.cronograma_tarea_padre_valido();

-- Un grupo no se cumple directamente: se cumplen sus subtareas.
DROP POLICY IF EXISTS cronograma_cumplimientos_insert ON public.cronograma_cumplimientos;
CREATE POLICY cronograma_cumplimientos_insert ON public.cronograma_cumplimientos FOR INSERT TO authenticated
  WITH CHECK (
    public.cronograma_programa_visible(cronograma_id)
    AND EXISTS (SELECT 1 FROM public.cronograma_tareas t
                WHERE t.id = tarea_id AND t.cronograma_id = cronograma_cumplimientos.cronograma_id
                  AND NOT t.eliminado AND NOT t.es_grupo)
    AND (public.cronograma_es_admin() OR (
      usuario_id = auth.uid()
      AND estado = 'VALIDO'
      AND tipo IN ('EVIDENCIA', 'MODULO')
      AND realizado_at BETWEEN now() - interval '1 day' AND now() + interval '1 day'
      AND EXISTS (SELECT 1 FROM public.cronogramas c
                  WHERE c.id = cronograma_cumplimientos.cronograma_id
                    AND make_date(cronograma_cumplimientos.anio, cronograma_cumplimientos.mes, 1)
                        BETWEEN date_trunc('month', c.fecha_inicio)::date AND c.fecha_fin)
    ))
  );

-- Historial: mover una actividad a otro grupo también se anota.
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
    'expuestos', 'evidencia_esperada', 'fecha_programada', 'detalle', 'tarea_padre_id']);
  IF d <> '{}'::jsonb THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
    VALUES (NEW.cronograma_id, NEW.id, 'ACTIVIDAD_MODIFICADA',
            jsonb_build_object('actividad', NEW.nombre, 'campos', d));
  END IF;
  RETURN NEW;
END $$;

COMMIT;

-- 2. VERIFICAR (SOLO LECTURA) -------------------------------------------------
-- Esperado: 2 filas (es_grupo boolean, tarea_padre_id uuid).
SELECT column_name, data_type FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'cronograma_tareas'
  AND column_name IN ('es_grupo', 'tarea_padre_id')
ORDER BY column_name;
-- Esperado: 2 filas (el check de un solo nivel y el trigger del padre).
SELECT conname FROM pg_constraint
WHERE conname IN ('cronograma_tareas_grupo_chk', 'trg_cronograma_tarea_padre');
-- Esperado: la política de INSERT menciona es_grupo.
SELECT position('es_grupo' IN with_check) > 0 AS bloquea_grupos
FROM pg_policies WHERE policyname = 'cronograma_cumplimientos_insert';
