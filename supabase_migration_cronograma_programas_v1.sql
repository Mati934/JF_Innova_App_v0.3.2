-- =============================================================================
-- PROGRAMA DE TRABAJO (módulo CRONOGRAMA_EMPRESAS) v1  ·  2026-12-07
-- Tablas nuevas: programa de trabajo de un cliente con período libre
-- (fecha_inicio..fecha_fin, hasta 24 meses), actividades con tipo (charla,
-- capacitación, inspección…) y destino de cierre (módulo de la app o evidencia),
-- meta por año y mes, cumplimientos (evidencia, registro de un módulo o
-- importado), historial de cargas de Excel y de cambios. Borrado lógico, sin DELETE.
-- No toca las tablas cronograma_* antiguas (quedan sin uso; se limpian aparte).
-- Evidencias: bucket existente `evidencias`, carpeta cronograma/<programa>/...
-- Plan: docs/planificacion/02_en_progreso/cronograma/PLAN.md.
-- Ejecutar MANUALMENTE. Reejecutable: sí (IF NOT EXISTS / CREATE OR REPLACE /
-- DROP ... IF EXISTS antes de cada CREATE POLICY y CREATE TRIGGER).
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA ------------------------------------------------------------
-- Esperado: 0 filas (las tablas nuevas no existen) en la primera ejecución.
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('cronogramas', 'cronograma_tareas', 'cronograma_tarea_metas',
                     'cronograma_cumplimientos', 'cronograma_importaciones',
                     'cronograma_accesos', 'cronograma_cambios');
-- Esperado: 1 fila cada una (funciones de permiso que se reutilizan).
SELECT proname FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND proname IN ('is_admin_user', 'user_has_empresa');

-- 1. CAMBIO ------------------------------------------------------------------
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'is_admin_user')
     OR NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'user_has_empresa') THEN
    RAISE EXCEPTION 'CRONO_V1_SIN_FUNCIONES: faltan is_admin_user/user_has_empresa';
  END IF;
END $$;

-- 1.1 Programa ---------------------------------------------------------------
-- Período libre: al crear se proponen 12 meses completos desde el mes actual; se puede cambiar.
CREATE TABLE IF NOT EXISTS public.cronogramas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cliente_nombre text NOT NULL CHECK (length(trim(cliente_nombre)) > 0),
  cliente_empresa_id uuid REFERENCES public.empresas(id),
  fecha_inicio date NOT NULL,
  fecha_fin date NOT NULL,
  nombre text NOT NULL DEFAULT 'Programa de trabajo',
  codigo text,
  version text,
  fecha_documento date,
  elaborado_por text,
  origen text NOT NULL DEFAULT 'MANUAL' CHECK (origen IN ('MANUAL', 'EXCEL')),
  visibilidad text NOT NULL DEFAULT 'TODAS' CHECK (visibilidad IN ('TODAS', 'RESTRINGIDA')),
  eliminado boolean NOT NULL DEFAULT false,
  eliminado_at timestamptz,
  eliminado_por uuid,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT cronogramas_periodo_chk CHECK (
    fecha_fin > fecha_inicio
    AND fecha_fin < (fecha_inicio + interval '24 months')::date
  )
);
CREATE INDEX IF NOT EXISTS idx_cronogramas_fin ON public.cronogramas (fecha_fin) WHERE NOT eliminado;

-- 1.2 Actividades ------------------------------------------------------------
-- tipo_actividad: qué es. tipo_cierre + modulo_key: dónde se registra
-- (MODULO = un módulo de la app; EVIDENCIA = cierre general con foto/archivo).
CREATE TABLE IF NOT EXISTS public.cronograma_tareas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cronograma_id uuid NOT NULL REFERENCES public.cronogramas(id),
  numero integer,
  nombre text NOT NULL CHECK (length(trim(nombre)) > 0),
  tipo_actividad text NOT NULL DEFAULT 'OTRO' CHECK (tipo_actividad IN
    ('CHARLA', 'CAPACITACION', 'INSPECCION', 'PROTOCOLO', 'CHEQUEO', 'MEDIDA', 'OTRO')),
  tipo_cierre text NOT NULL DEFAULT 'EVIDENCIA' CHECK (tipo_cierre IN ('EVIDENCIA', 'MODULO')),
  modulo_key text,
  responsable_texto text,
  expuestos text,
  evidencia_esperada text,
  fecha_programada date,
  detalle text,
  orden integer NOT NULL DEFAULT 0,
  origen text NOT NULL DEFAULT 'MANUAL' CHECK (origen IN ('MANUAL', 'EXCEL')),
  importacion_id uuid,
  eliminado boolean NOT NULL DEFAULT false,
  eliminado_at timestamptz,
  eliminado_por uuid,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT cronograma_tareas_modulo_chk
    CHECK (tipo_cierre <> 'MODULO' OR modulo_key IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS idx_cronograma_tareas_cronograma
  ON public.cronograma_tareas (cronograma_id) WHERE NOT eliminado;

-- 1.3 Meta por año y mes (una fila por mes del período) ----------------------
CREATE TABLE IF NOT EXISTS public.cronograma_tarea_metas (
  tarea_id uuid NOT NULL REFERENCES public.cronograma_tareas(id) ON DELETE CASCADE,
  anio smallint NOT NULL CHECK (anio BETWEEN 2000 AND 2100),
  mes smallint NOT NULL CHECK (mes BETWEEN 1 AND 12),
  veces smallint NOT NULL DEFAULT 0 CHECK (veces BETWEEN 0 AND 31),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (tarea_id, anio, mes)
);

-- 1.4 Cargas de Excel ----------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.cronograma_importaciones (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cronograma_id uuid NOT NULL REFERENCES public.cronogramas(id),
  archivo_nombre text NOT NULL,
  hoja text,
  filas_ok integer NOT NULL DEFAULT 0,
  filas_omitidas integer NOT NULL DEFAULT 0,
  con_realizado boolean NOT NULL DEFAULT false,
  reemplazo boolean NOT NULL DEFAULT false,
  avisos jsonb NOT NULL DEFAULT '[]'::jsonb,
  usuario_id uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 1.5 Cumplimientos ------------------------------------------------------------
-- Cuenta en (anio, mes). registro_id = id del registro del módulo (ej. la
-- actividad formativa) cuando la app lo conoce.
CREATE TABLE IF NOT EXISTS public.cronograma_cumplimientos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cronograma_id uuid NOT NULL REFERENCES public.cronogramas(id),
  tarea_id uuid NOT NULL REFERENCES public.cronograma_tareas(id),
  anio smallint NOT NULL CHECK (anio BETWEEN 2000 AND 2100),
  mes smallint NOT NULL CHECK (mes BETWEEN 1 AND 12),
  tipo text NOT NULL CHECK (tipo IN ('EVIDENCIA', 'MODULO', 'IMPORTADO')),
  comentario text,
  archivo_path text,
  archivo_url text,
  archivo_nombre text,
  archivo_mime text,
  modulo_key text,
  registro_id uuid,
  estado text NOT NULL DEFAULT 'VALIDO' CHECK (estado IN ('VALIDO', 'ANULADO')),
  motivo_anulacion text,
  anulado_por uuid,
  anulado_at timestamptz,
  usuario_id uuid DEFAULT auth.uid(),
  realizado_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_cronograma_cumpl_tarea
  ON public.cronograma_cumplimientos (tarea_id, anio, mes) WHERE estado = 'VALIDO';
CREATE INDEX IF NOT EXISTS idx_cronograma_cumpl_cronograma
  ON public.cronograma_cumplimientos (cronograma_id);
-- Un registro de módulo cumple una sola actividad y un solo mes.
CREATE UNIQUE INDEX IF NOT EXISTS uq_cronograma_cumpl_registro
  ON public.cronograma_cumplimientos (registro_id)
  WHERE registro_id IS NOT NULL AND estado = 'VALIDO';

-- 1.6 Accesos (solo con visibilidad RESTRINGIDA; preparado para después) -------
CREATE TABLE IF NOT EXISTS public.cronograma_accesos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cronograma_id uuid NOT NULL REFERENCES public.cronogramas(id),
  empresa_id uuid NOT NULL REFERENCES public.empresas(id),
  usuario_id uuid,
  activo boolean NOT NULL DEFAULT true,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_cronograma_accesos
  ON public.cronograma_accesos (cronograma_id, empresa_id, coalesce(usuario_id, '00000000-0000-0000-0000-000000000000'::uuid));

-- 1.7 updated_at / updated_by ----------------------------------------------------
CREATE OR REPLACE FUNCTION public.touch_cronograma_programa_updated_at()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.touch_cronograma_programa_updated_by()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  NEW.updated_by := auth.uid();
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_cronogramas_updated_at ON public.cronogramas;
CREATE TRIGGER trg_cronogramas_updated_at BEFORE UPDATE ON public.cronogramas
  FOR EACH ROW EXECUTE FUNCTION public.touch_cronograma_programa_updated_by();
DROP TRIGGER IF EXISTS trg_cronograma_tareas_updated_at ON public.cronograma_tareas;
CREATE TRIGGER trg_cronograma_tareas_updated_at BEFORE UPDATE ON public.cronograma_tareas
  FOR EACH ROW EXECUTE FUNCTION public.touch_cronograma_programa_updated_by();
DROP TRIGGER IF EXISTS trg_cronograma_tarea_metas_updated_at ON public.cronograma_tarea_metas;
CREATE TRIGGER trg_cronograma_tarea_metas_updated_at BEFORE UPDATE ON public.cronograma_tarea_metas
  FOR EACH ROW EXECUTE FUNCTION public.touch_cronograma_programa_updated_at();

-- 1.7b Admin del módulo -------------------------------------------------------
-- is_admin_user() es verdadero para el admin de CUALQUIER empresa (ej. Aquachile
-- tiene admins y no tiene el módulo). Aquí solo cuenta el admin de una empresa
-- con CRONOGRAMA_EMPRESAS habilitado, o el superadmin (empresa administradora).
CREATE OR REPLACE FUNCTION public.cronograma_es_admin()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.is_admin_user() AND (
    EXISTS (SELECT 1 FROM public.usuario_empresas ue
            JOIN public.empresas e ON e.id = ue.empresa_id
            WHERE ue.usuario_id = auth.uid() AND e.es_administradora)
    OR EXISTS (SELECT 1 FROM public.usuarios u
               JOIN public.empresas e ON e.id = u.empresa_id
               WHERE u.id = auth.uid() AND e.es_administradora)
    OR EXISTS (SELECT 1 FROM public.empresa_modulos em
               WHERE em.modulo_key = 'CRONOGRAMA_EMPRESAS'
                 AND coalesce(em.habilitado, true)
                 AND public.user_has_empresa(em.empresa_id))
  );
$$;

-- 1.8 Un cumplimiento solo se anula ------------------------------------------
-- Quien no es admin solo puede pasar su registro de VALIDO a ANULADO, a su
-- nombre y con motivo; no puede cambiar la actividad, el mes, el archivo ni reactivarlo.
CREATE OR REPLACE FUNCTION public.cronograma_cumplimiento_solo_anular()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF public.cronograma_es_admin() THEN
    RETURN NEW;
  END IF;
  IF OLD.estado <> 'VALIDO' OR NEW.estado <> 'ANULADO'
     OR (NEW.cronograma_id, NEW.tarea_id, NEW.anio, NEW.mes, NEW.tipo, NEW.comentario,
         NEW.archivo_path, NEW.archivo_url, NEW.archivo_nombre, NEW.archivo_mime,
         NEW.modulo_key, NEW.registro_id, NEW.usuario_id, NEW.realizado_at, NEW.created_at)
        IS DISTINCT FROM
        (OLD.cronograma_id, OLD.tarea_id, OLD.anio, OLD.mes, OLD.tipo, OLD.comentario,
         OLD.archivo_path, OLD.archivo_url, OLD.archivo_nombre, OLD.archivo_mime,
         OLD.modulo_key, OLD.registro_id, OLD.usuario_id, OLD.realizado_at, OLD.created_at)
     OR NEW.anulado_por IS DISTINCT FROM auth.uid()
     OR NEW.anulado_at IS NULL
     OR coalesce(trim(NEW.motivo_anulacion), '') = ''
  THEN
    RAISE EXCEPTION 'CRONO_CUMPLIMIENTO_SOLO_ANULAR: solo se puede anular el registro'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_cronograma_cumpl_solo_anular ON public.cronograma_cumplimientos;
CREATE TRIGGER trg_cronograma_cumpl_solo_anular BEFORE UPDATE ON public.cronograma_cumplimientos
  FOR EACH ROW EXECUTE FUNCTION public.cronograma_cumplimiento_solo_anular();

-- 1.9 Quién puede ver un programa ------------------------------------------------
-- Admin del módulo: todos. Resto: programas no eliminados; con visibilidad TODAS si alguna
-- de sus empresas tiene el módulo CRONOGRAMA_EMPRESAS habilitado; con
-- RESTRINGIDA solo si hay un acceso para su empresa (y su usuario, si se indica).
CREATE OR REPLACE FUNCTION public.cronograma_programa_visible(p_cronograma_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.cronograma_es_admin() OR EXISTS (
    SELECT 1 FROM public.cronogramas c
    WHERE c.id = p_cronograma_id
      AND NOT c.eliminado
      AND (
        (c.visibilidad = 'TODAS' AND EXISTS (
          SELECT 1 FROM public.empresa_modulos em
          WHERE em.modulo_key = 'CRONOGRAMA_EMPRESAS'
            AND coalesce(em.habilitado, true)
            AND public.user_has_empresa(em.empresa_id)))
        OR (c.visibilidad = 'RESTRINGIDA' AND EXISTS (
          SELECT 1 FROM public.cronograma_accesos a
          WHERE a.cronograma_id = c.id AND a.activo
            AND public.user_has_empresa(a.empresa_id)
            AND (a.usuario_id IS NULL OR a.usuario_id = auth.uid())))
      )
  );
$$;

-- 1.9b Historial de cambios ----------------------------------------------------
-- Lo escriben solo los triggers (SECURITY DEFINER); nadie inserta a mano.
-- Programa: creado / modificado (campos que cambiaron, antes y después) / eliminado.
-- Actividad: agregada a mano / modificada / eliminada. Meta: veces de un mes.
-- Excel: cada carga. Las actividades y metas que trae el Excel no se anotan una
-- por una (queda la carga), ni las metas de una actividad recién creada.
CREATE TABLE IF NOT EXISTS public.cronograma_cambios (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cronograma_id uuid NOT NULL REFERENCES public.cronogramas(id),
  tarea_id uuid REFERENCES public.cronograma_tareas(id),
  accion text NOT NULL CHECK (accion IN (
    'PROGRAMA_CREADO', 'PROGRAMA_MODIFICADO', 'PROGRAMA_ELIMINADO',
    'ACTIVIDAD_AGREGADA', 'ACTIVIDAD_MODIFICADA', 'ACTIVIDAD_ELIMINADA',
    'META_CAMBIADA', 'EXCEL_CARGADO')),
  detalle jsonb NOT NULL DEFAULT '{}'::jsonb,
  usuario_id uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_cronograma_cambios_programa
  ON public.cronograma_cambios (cronograma_id, created_at DESC);

-- Campos que cambiaron: {"campo": {"antes": .., "despues": ..}}.
CREATE OR REPLACE FUNCTION public.cronograma_diff(p_old jsonb, p_new jsonb, p_campos text[])
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT coalesce(jsonb_object_agg(k, jsonb_build_object('antes', p_old -> k, 'despues', p_new -> k)),
                  '{}'::jsonb)
  FROM unnest(p_campos) AS k
  WHERE (p_old -> k) IS DISTINCT FROM (p_new -> k);
$$;

CREATE OR REPLACE FUNCTION public.cronograma_log_programa()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE d jsonb;
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, accion, detalle)
    VALUES (NEW.id, 'PROGRAMA_CREADO', jsonb_build_object(
      'cliente_nombre', NEW.cliente_nombre, 'fecha_inicio', NEW.fecha_inicio, 'fecha_fin', NEW.fecha_fin));
    RETURN NEW;
  END IF;
  IF NEW.eliminado AND NOT OLD.eliminado THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, accion) VALUES (NEW.id, 'PROGRAMA_ELIMINADO');
    RETURN NEW;
  END IF;
  d := public.cronograma_diff(to_jsonb(OLD), to_jsonb(NEW), ARRAY[
    'cliente_nombre', 'cliente_empresa_id', 'fecha_inicio', 'fecha_fin', 'nombre', 'codigo',
    'version', 'fecha_documento', 'elaborado_por', 'visibilidad']);
  IF d <> '{}'::jsonb THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, accion, detalle)
    VALUES (NEW.id, 'PROGRAMA_MODIFICADO', d);
  END IF;
  RETURN NEW;
END $$;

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
    'expuestos', 'evidencia_esperada', 'fecha_programada', 'detalle']);
  IF d <> '{}'::jsonb THEN
    INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
    VALUES (NEW.cronograma_id, NEW.id, 'ACTIVIDAD_MODIFICADA',
            jsonb_build_object('actividad', NEW.nombre, 'campos', d));
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.cronograma_log_meta()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_antes smallint;
  v_programa uuid;
  v_nombre text;
  v_creada timestamptz;
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.veces IS NOT DISTINCT FROM OLD.veces THEN RETURN NEW; END IF;
    v_antes := OLD.veces;
  ELSE
    IF NEW.veces = 0 THEN RETURN NEW; END IF;
    v_antes := 0;
  END IF;
  SELECT t.cronograma_id, t.nombre, t.created_at INTO v_programa, v_nombre, v_creada
  FROM public.cronograma_tareas t WHERE t.id = NEW.tarea_id;
  IF TG_OP = 'INSERT' AND v_creada > now() - interval '10 minutes' THEN
    RETURN NEW;  -- metas de una actividad recién creada (a mano o por Excel)
  END IF;
  INSERT INTO public.cronograma_cambios (cronograma_id, tarea_id, accion, detalle)
  VALUES (v_programa, NEW.tarea_id, 'META_CAMBIADA', jsonb_build_object(
    'actividad', v_nombre, 'anio', NEW.anio, 'mes', NEW.mes, 'antes', v_antes, 'despues', NEW.veces));
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.cronograma_log_importacion()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  INSERT INTO public.cronograma_cambios (cronograma_id, accion, detalle)
  VALUES (NEW.cronograma_id, 'EXCEL_CARGADO', jsonb_build_object(
    'archivo', NEW.archivo_nombre, 'hoja', NEW.hoja, 'filas', NEW.filas_ok,
    'omitidas', NEW.filas_omitidas, 'reemplazo', NEW.reemplazo));
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_cronogramas_log ON public.cronogramas;
CREATE TRIGGER trg_cronogramas_log AFTER INSERT OR UPDATE ON public.cronogramas
  FOR EACH ROW EXECUTE FUNCTION public.cronograma_log_programa();
DROP TRIGGER IF EXISTS trg_cronograma_tareas_log ON public.cronograma_tareas;
CREATE TRIGGER trg_cronograma_tareas_log AFTER INSERT OR UPDATE ON public.cronograma_tareas
  FOR EACH ROW EXECUTE FUNCTION public.cronograma_log_tarea();
DROP TRIGGER IF EXISTS trg_cronograma_tarea_metas_log ON public.cronograma_tarea_metas;
CREATE TRIGGER trg_cronograma_tarea_metas_log AFTER INSERT OR UPDATE ON public.cronograma_tarea_metas
  FOR EACH ROW EXECUTE FUNCTION public.cronograma_log_meta();
DROP TRIGGER IF EXISTS trg_cronograma_importaciones_log ON public.cronograma_importaciones;
CREATE TRIGGER trg_cronograma_importaciones_log AFTER INSERT ON public.cronograma_importaciones
  FOR EACH ROW EXECUTE FUNCTION public.cronograma_log_importacion();

-- 1.10 RLS -------------------------------------------------------------------------
ALTER TABLE public.cronogramas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cronograma_tareas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cronograma_tarea_metas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cronograma_importaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cronograma_cumplimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cronograma_accesos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cronograma_cambios ENABLE ROW LEVEL SECURITY;

-- Programas: ver si es visible; crear y editar (incluido el borrado lógico) solo admin.
DROP POLICY IF EXISTS cronogramas_select ON public.cronogramas;
CREATE POLICY cronogramas_select ON public.cronogramas FOR SELECT TO authenticated
  USING (public.cronograma_programa_visible(id));
DROP POLICY IF EXISTS cronogramas_insert ON public.cronogramas;
CREATE POLICY cronogramas_insert ON public.cronogramas FOR INSERT TO authenticated
  WITH CHECK (public.cronograma_es_admin());
DROP POLICY IF EXISTS cronogramas_update ON public.cronogramas;
CREATE POLICY cronogramas_update ON public.cronogramas FOR UPDATE TO authenticated
  USING (public.cronograma_es_admin()) WITH CHECK (public.cronograma_es_admin());

-- Actividades.
DROP POLICY IF EXISTS cronograma_tareas_select ON public.cronograma_tareas;
CREATE POLICY cronograma_tareas_select ON public.cronograma_tareas FOR SELECT TO authenticated
  USING (public.cronograma_programa_visible(cronograma_id));
DROP POLICY IF EXISTS cronograma_tareas_insert ON public.cronograma_tareas;
CREATE POLICY cronograma_tareas_insert ON public.cronograma_tareas FOR INSERT TO authenticated
  WITH CHECK (public.cronograma_es_admin());
DROP POLICY IF EXISTS cronograma_tareas_update ON public.cronograma_tareas;
CREATE POLICY cronograma_tareas_update ON public.cronograma_tareas FOR UPDATE TO authenticated
  USING (public.cronograma_es_admin()) WITH CHECK (public.cronograma_es_admin());

-- Metas (se reescriben al editar: admin puede insertar, actualizar y borrar filas de meta).
DROP POLICY IF EXISTS cronograma_tarea_metas_select ON public.cronograma_tarea_metas;
CREATE POLICY cronograma_tarea_metas_select ON public.cronograma_tarea_metas FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.cronograma_tareas t
                 WHERE t.id = tarea_id AND public.cronograma_programa_visible(t.cronograma_id)));
DROP POLICY IF EXISTS cronograma_tarea_metas_admin ON public.cronograma_tarea_metas;
CREATE POLICY cronograma_tarea_metas_admin ON public.cronograma_tarea_metas FOR ALL TO authenticated
  USING (public.cronograma_es_admin()) WITH CHECK (public.cronograma_es_admin());

-- Cargas de Excel: solo admin.
DROP POLICY IF EXISTS cronograma_importaciones_admin ON public.cronograma_importaciones;
CREATE POLICY cronograma_importaciones_admin ON public.cronograma_importaciones FOR ALL TO authenticated
  USING (public.cronograma_es_admin()) WITH CHECK (public.cronograma_es_admin());

-- Cumplimientos: ver y registrar si el programa es visible. La actividad debe ser
-- del programa y no estar eliminada. Quien no es admin registra a su nombre, VALIDO,
-- de tipo EVIDENCIA o MODULO, en un mes del período y con fecha de hoy (el admin
-- además importa). Anular: el autor o un admin (trigger 1.8). Sin DELETE.
DROP POLICY IF EXISTS cronograma_cumplimientos_select ON public.cronograma_cumplimientos;
CREATE POLICY cronograma_cumplimientos_select ON public.cronograma_cumplimientos FOR SELECT TO authenticated
  USING (public.cronograma_programa_visible(cronograma_id));
DROP POLICY IF EXISTS cronograma_cumplimientos_insert ON public.cronograma_cumplimientos;
CREATE POLICY cronograma_cumplimientos_insert ON public.cronograma_cumplimientos FOR INSERT TO authenticated
  WITH CHECK (
    public.cronograma_programa_visible(cronograma_id)
    AND EXISTS (SELECT 1 FROM public.cronograma_tareas t
                WHERE t.id = tarea_id AND t.cronograma_id = cronograma_cumplimientos.cronograma_id
                  AND NOT t.eliminado)
    AND (public.cronograma_es_admin() OR (
      usuario_id = auth.uid()
      AND estado = 'VALIDO'
      AND tipo IN ('EVIDENCIA', 'MODULO')
      AND realizado_at BETWEEN now() - interval '1 day' AND now() + interval '1 day'
      AND EXISTS (SELECT 1 FROM public.cronogramas c
                  WHERE c.id = cronograma_cumplimientos.cronograma_id
                    AND make_date(cronograma_cumplimientos.anio, cronograma_cumplimientos.mes, 1) BETWEEN date_trunc('month', c.fecha_inicio)::date
                                                    AND c.fecha_fin)
    ))
  );
DROP POLICY IF EXISTS cronograma_cumplimientos_update ON public.cronograma_cumplimientos;
CREATE POLICY cronograma_cumplimientos_update ON public.cronograma_cumplimientos FOR UPDATE TO authenticated
  USING (usuario_id = auth.uid() OR public.cronograma_es_admin())
  WITH CHECK (usuario_id = auth.uid() OR public.cronograma_es_admin());

-- Historial: lo ve quien ve el programa; solo lo escriben los triggers.
DROP POLICY IF EXISTS cronograma_cambios_select ON public.cronograma_cambios;
CREATE POLICY cronograma_cambios_select ON public.cronograma_cambios FOR SELECT TO authenticated
  USING (public.cronograma_programa_visible(cronograma_id));

-- Accesos: admin administra; cada uno ve los de programas visibles.
DROP POLICY IF EXISTS cronograma_accesos_select ON public.cronograma_accesos;
CREATE POLICY cronograma_accesos_select ON public.cronograma_accesos FOR SELECT TO authenticated
  USING (public.cronograma_programa_visible(cronograma_id));
DROP POLICY IF EXISTS cronograma_accesos_admin ON public.cronograma_accesos;
CREATE POLICY cronograma_accesos_admin ON public.cronograma_accesos FOR ALL TO authenticated
  USING (public.cronograma_es_admin()) WITH CHECK (public.cronograma_es_admin());

COMMIT;

-- 2. VERIFICAR (SOLO LECTURA) -------------------------------------------------
-- Esperado: 7 filas, todas con rowsecurity = true.
SELECT tablename, rowsecurity FROM pg_tables
WHERE schemaname = 'public'
  AND tablename IN ('cronogramas', 'cronograma_tareas', 'cronograma_tarea_metas',
                    'cronograma_cumplimientos', 'cronograma_importaciones',
                    'cronograma_accesos', 'cronograma_cambios')
ORDER BY tablename;
-- Esperado: 15 políticas.
SELECT count(*) AS politicas FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('cronogramas', 'cronograma_tareas', 'cronograma_tarea_metas',
                    'cronograma_cumplimientos', 'cronograma_importaciones',
                    'cronograma_accesos', 'cronograma_cambios');
-- Esperado: 8 triggers (updated_at x3 + solo_anular + historial x4).
SELECT tgname FROM pg_trigger
WHERE tgname IN ('trg_cronogramas_updated_at', 'trg_cronograma_tareas_updated_at',
                 'trg_cronograma_tarea_metas_updated_at', 'trg_cronograma_cumpl_solo_anular',
                 'trg_cronogramas_log', 'trg_cronograma_tareas_log',
                 'trg_cronograma_tarea_metas_log', 'trg_cronograma_importaciones_log')
ORDER BY tgname;
