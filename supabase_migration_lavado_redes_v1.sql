-- =============================================================================
-- MODULO LAVADO DE REDES  ·  2026-12-30
-- Crea las tablas de la ficha diaria de lavado de redes (cabecera, operarios y una fila por red), su numero propio
-- por empresa (LR-NNNN, contador LAVADO_REDES en numeradores_informe), RLS, la funcion de sugerencias
-- (lavado_redes_sugerencias) y la rama en el Historial, que gana la columna general `detalle` (jsonb, NULL en los demas
-- modulos). historial_autorizado se recrea (cambia su tipo de retorno) con los mismos permisos.
-- Habilita el modulo SOLO en Servimaf (prueba). Plan: docs/planificacion/02_en_progreso/lavado_redes/PLAN.md
-- Reejecutable: si. No borra datos. Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- APLICADO en la base real el 2026-12-30, con autoprueba en la misma transaccion (numero, permisos e Historial intacto).
-- =============================================================================

-- 0. SOLO LECTURA. Esperado la primera vez: NULL, 18 columnas en la vista, 5 funciones, 1 empresa.
SELECT to_regclass('public.lavado_redes_fichas') AS fichas,
  (SELECT count(*) FROM pg_attribute WHERE attrelid = 'public.historial_unificado'::regclass AND attnum > 0) AS columnas_vista,
  (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public'
     AND p.proname IN ('next_numero_informe', 'is_admin_user', 'is_superadmin_user', 'user_has_empresa',
                       'resolver_empresa_usuario')) AS funciones,
  (SELECT count(*) FROM public.empresas WHERE nombre = 'Servimaf') AS servimaf;

-- 1. CAMBIO
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.empresas WHERE nombre = 'Servimaf') THEN
    RAISE EXCEPTION 'LR_EMPRESA_FALTA: no existe la empresa Servimaf';
  END IF;
END $$;

-- 1.1 Ficha: una por jornada de trabajo.
CREATE TABLE IF NOT EXISTS public.lavado_redes_fichas (
  id UUID PRIMARY KEY,
  empresa_id UUID REFERENCES public.empresas(id),
  usuario_id UUID,
  fecha_realizacion DATE NOT NULL,
  centro_nombre TEXT NOT NULL,
  estado_puerto TEXT NOT NULL DEFAULT 'NORMAL' CHECK (estado_puerto IN ('NORMAL', 'CERRADO', 'OTRO')),
  estado_puerto_otro TEXT,
  numero_talonario TEXT,
  hora_ingreso TEXT NOT NULL CHECK (hora_ingreso ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  hora_ingreso_editada BOOLEAN NOT NULL DEFAULT false,
  hora_salida TEXT NOT NULL CHECK (hora_salida ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  hora_salida_editada BOOLEAN NOT NULL DEFAULT false,
  observaciones TEXT,
  firma_servicio_nombre TEXT NOT NULL,
  firma_centro_nombre TEXT NOT NULL,
  total_m2 NUMERIC(12,2) NOT NULL CHECK (total_m2 > 0),
  estado_final TEXT NOT NULL DEFAULT 'Finalizado' CHECK (estado_final IN ('Borrador', 'Finalizado', 'Eliminada')),
  -- Los asigna el trigger al quedar Finalizado.
  numero INTEGER,
  correlativo TEXT,
  pdf_url TEXT,
  pdf_version TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT lavado_redes_fichas_puerto_otro_check
    CHECK (estado_puerto <> 'OTRO' OR COALESCE(estado_puerto_otro, '') <> '')
);
CREATE INDEX IF NOT EXISTS idx_lavado_redes_fichas_empresa_fecha
  ON public.lavado_redes_fichas(empresa_id, fecha_realizacion DESC);
CREATE INDEX IF NOT EXISTS idx_lavado_redes_fichas_usuario ON public.lavado_redes_fichas(usuario_id);

-- 1.2 Operarios que trabajaron (copia del nombre de ese dia).
CREATE TABLE IF NOT EXISTS public.lavado_redes_operarios (
  id UUID PRIMARY KEY,
  ficha_id UUID NOT NULL REFERENCES public.lavado_redes_fichas(id) ON DELETE CASCADE,
  orden INTEGER NOT NULL DEFAULT 0,
  rut TEXT NOT NULL,
  nombre TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_lavado_redes_operarios_ficha ON public.lavado_redes_operarios(ficha_id);

-- 1.3 Redes lavadas: una fila por red.
CREATE TABLE IF NOT EXISTS public.lavado_redes_detalle (
  id UUID PRIMARY KEY,
  ficha_id UUID NOT NULL REFERENCES public.lavado_redes_fichas(id) ON DELETE CASCADE,
  orden INTEGER NOT NULL DEFAULT 0,
  tipo_red TEXT NOT NULL CHECK (tipo_red IN ('PECERA', 'LOBERA', 'OTRA')),
  tipo_red_otro TEXT,
  parte TEXT CHECK (parte IN ('LATERAL', 'TAPA_FRONTAL', 'CIELO', 'OTRA')),
  parte_otra TEXT,
  jaula TEXT,
  codigo_red TEXT,
  metodo TEXT NOT NULL CHECK (metodo IN ('DISCO', 'LANZA', 'OTRO')),
  metodo_otro TEXT,
  ancho_m NUMERIC(8,2) CHECK (ancho_m > 0),
  paredes INTEGER CHECK (paredes > 0),
  profundidad_m NUMERIC(8,2) CHECK (profundidad_m > 0),
  m2 NUMERIC(12,2) NOT NULL CHECK (m2 > 0),
  -- true: el operario escribio los m2 en vez de usar ancho x paredes x profundidad.
  m2_manual BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT lavado_redes_detalle_otros_check CHECK (
    (tipo_red <> 'OTRA' OR COALESCE(tipo_red_otro, '') <> '')
    AND (metodo <> 'OTRO' OR COALESCE(metodo_otro, '') <> '')
    AND (parte IS DISTINCT FROM 'OTRA' OR COALESCE(parte_otra, '') <> ''))
);
CREATE INDEX IF NOT EXISTS idx_lavado_redes_detalle_ficha ON public.lavado_redes_detalle(ficha_id);

-- 1.4 Numero propio por empresa (no se reutiliza ni se pisa).
CREATE OR REPLACE FUNCTION public.assign_lavado_redes_numero()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
  NEW.updated_at := now();
  IF NEW.empresa_id IS NULL THEN
    NEW.empresa_id := public.resolver_empresa_usuario(NEW.usuario_id);
  END IF;

  -- El sync sube con upsert: si la fila ya existe, numera el BEFORE UPDATE (no gasta numeros en reintentos).
  IF TG_OP = 'INSERT' AND EXISTS (SELECT 1 FROM public.lavado_redes_fichas WHERE id = NEW.id) THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.numero := NULL;
    NEW.correlativo := NULL;
  ELSE
    NEW.numero := OLD.numero;
    NEW.correlativo := OLD.correlativo;
    -- Una baja no se revierte con un reintento del sync.
    IF OLD.estado_final = 'Eliminada' THEN
      NEW.estado_final := 'Eliminada';
    END IF;
  END IF;

  IF NEW.estado_final = 'Finalizado' AND NEW.numero IS NULL THEN
    IF NEW.empresa_id IS NULL THEN
      RAISE EXCEPTION 'LR_SIN_EMPRESA: ficha % sin empresa', NEW.id;
    END IF;
    NEW.numero := public.next_numero_informe(NEW.empresa_id, 'LAVADO_REDES', 0);
    NEW.correlativo := 'LR-' || LPAD(NEW.numero::text, GREATEST(4, length(NEW.numero::text)), '0');
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_lavado_redes_numero ON public.lavado_redes_fichas;
CREATE TRIGGER trg_lavado_redes_numero
  BEFORE INSERT OR UPDATE ON public.lavado_redes_fichas
  FOR EACH ROW EXECUTE FUNCTION public.assign_lavado_redes_numero();

-- 1.5 RLS: cada cuenta escribe lo suyo en su empresa; el admin lee lo de sus empresas.
ALTER TABLE public.lavado_redes_fichas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lavado_redes_operarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lavado_redes_detalle ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS lavado_redes_fichas_owner_all ON public.lavado_redes_fichas;
CREATE POLICY lavado_redes_fichas_owner_all ON public.lavado_redes_fichas
  FOR ALL TO authenticated
  USING (usuario_id = auth.uid())
  WITH CHECK (usuario_id = auth.uid() AND public.user_has_empresa(empresa_id));

DROP POLICY IF EXISTS lavado_redes_fichas_admin_select ON public.lavado_redes_fichas;
CREATE POLICY lavado_redes_fichas_admin_select ON public.lavado_redes_fichas
  FOR SELECT TO authenticated
  USING (public.is_superadmin_user() OR (public.is_admin_user() AND public.user_has_empresa(empresa_id)));

DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['lavado_redes_operarios', 'lavado_redes_detalle'] LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', t || '_owner_all', t);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR ALL TO authenticated
         USING (EXISTS (SELECT 1 FROM public.lavado_redes_fichas f WHERE f.id = ficha_id AND f.usuario_id = auth.uid()))
         WITH CHECK (EXISTS (SELECT 1 FROM public.lavado_redes_fichas f WHERE f.id = ficha_id AND f.usuario_id = auth.uid()))',
      t || '_owner_all', t);
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', t || '_admin_select', t);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR SELECT TO authenticated
         USING (EXISTS (SELECT 1 FROM public.lavado_redes_fichas f WHERE f.id = ficha_id
                  AND (public.is_superadmin_user() OR (public.is_admin_user() AND public.user_has_empresa(f.empresa_id)))))',
      t || '_admin_select', t);
  END LOOP;
END $$;

REVOKE ALL ON public.lavado_redes_fichas, public.lavado_redes_operarios, public.lavado_redes_detalle FROM anon;

-- 1.6 Sugerencias: lo ya escrito en las fichas de la empresa (sin tablas de maestros aparte).
CREATE OR REPLACE FUNCTION public.lavado_redes_sugerencias(p_empresa_id uuid)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $$
  WITH f AS (
    SELECT * FROM public.lavado_redes_fichas
     WHERE empresa_id = p_empresa_id AND estado_final = 'Finalizado'
       AND (public.user_has_empresa(p_empresa_id) OR public.is_superadmin_user())
  )
  SELECT jsonb_build_object(
    'centros', COALESCE((SELECT jsonb_agg(c.centro_nombre ORDER BY c.n DESC, c.centro_nombre) FROM (
        SELECT centro_nombre, count(*) AS n FROM f GROUP BY 1 ORDER BY 2 DESC LIMIT 200) c), '[]'::jsonb),
    'personas', COALESCE((SELECT jsonb_agg(jsonb_build_object('rut', p.rut, 'nombre', p.nombre) ORDER BY p.fecha DESC) FROM (
        SELECT DISTINCT ON (o.rut) o.rut, o.nombre, f.created_at AS fecha
          FROM public.lavado_redes_operarios o JOIN f ON f.id = o.ficha_id
         ORDER BY o.rut, f.created_at DESC) p), '[]'::jsonb),
    'firmantes', COALESCE((SELECT jsonb_agg(jsonb_build_object('centro', s.centro_nombre, 'nombre', s.firma_centro_nombre)
                                            ORDER BY s.created_at DESC) FROM (
        SELECT DISTINCT ON (centro_nombre, firma_centro_nombre) centro_nombre, firma_centro_nombre, created_at
          FROM f ORDER BY centro_nombre, firma_centro_nombre, created_at DESC) s), '[]'::jsonb),
    'codigos', COALESCE((SELECT jsonb_agg(jsonb_build_object('centro', k.centro_nombre, 'jaula', k.jaula, 'tipo', k.tipo_red,
                                                            'parte', k.parte, 'codigo', k.codigo_red)) FROM (
        SELECT DISTINCT ON (f.centro_nombre, d.jaula, d.tipo_red, d.parte)
               f.centro_nombre, d.jaula, d.tipo_red, d.parte, d.codigo_red
          FROM public.lavado_redes_detalle d JOIN f ON f.id = d.ficha_id
         WHERE COALESCE(d.jaula, '') <> '' AND COALESCE(d.codigo_red, '') <> ''
         ORDER BY f.centro_nombre, d.jaula, d.tipo_red, d.parte, f.fecha_realizacion DESC, f.created_at DESC) k), '[]'::jsonb)
  );
$$;
REVOKE ALL ON FUNCTION public.lavado_redes_sugerencias(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.lavado_redes_sugerencias(uuid) TO authenticated;

-- 1.7 Historial: misma vista + columna general `detalle` al final + rama de lavado de redes.
DROP FUNCTION IF EXISTS public.historial_autorizado(uuid, uuid, uuid, text);

CREATE OR REPLACE VIEW public.historial_unificado AS
 SELECT a.id::text AS id,
    'Inspección'::text AS modulo,
    a.tipo_actividad::text AS tipo_registro,
    a.estado_final::text AS estado,
    -- La columna es varchar en la vista actual: CREATE OR REPLACE VIEW no permite cambiarle el tipo.
    COALESCE(c.nombre,
      (CASE WHEN a.es_pre_zarpe THEN 'Sin centro (pre zarpe)' ELSE 'Sin ubicación' END)::character varying) AS ubicacion,
    a.fecha_realizacion::timestamp with time zone AS fecha_realizacion,
    a.numero_informe::text AS numero_reporte,
    a.pdf_url,
    NULL::text AS pdf_certificado_url,
    u.nombre_completo AS inspector_nombre,
    COALESCE(a.numero_seguimiento, 0) AS numero_seguimiento,
    a.usuario_id,
    a.centro_id,
    a.embarcacion_id,
    a.empresa_id,
    a.es_pre_zarpe,
    a.formato_informe,
    COALESCE(c.area_id, a.area_id) AS area_id,
    NULL::jsonb AS detalle
   FROM actividades a
     LEFT JOIN centros c ON c.id = a.centro_id
     LEFT JOIN usuarios u ON u.id = a.usuario_id
  WHERE a.estado_final <> ALL (ARRAY['Eliminada'::estado_actividad, 'En Progreso'::estado_actividad])
UNION ALL
 SELECT v.id::text AS id,
        CASE
            WHEN v.tipo_actividad = 'VISITA_R004'::text THEN 'Inspección Extintores'::text
            WHEN v.tipo_actividad = 'MANTENCION_PROSESSO'::text THEN 'Mantención de Extintores'::text
            ELSE 'Visita Técnica'::text
        END AS modulo,
    v.tipo_actividad AS tipo_registro,
    v.estado_final AS estado,
    COALESCE(NULLIF(v.cliente_nombre, ''::text), NULLIF(v.lugar_visita, ''::text), 'Sin ubicación'::text) AS ubicacion,
    v.fecha_realizacion,
    v.cert_numero AS numero_reporte,
    v.pdf_url,
    v.pdf_certificado_url,
    u.nombre_completo AS inspector_nombre,
    0 AS numero_seguimiento,
    v.usuario_id,
    NULL::uuid AS centro_id,
    NULL::uuid AS embarcacion_id,
    v.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM visitas_tecnicas v
     LEFT JOIN usuarios u ON u.id = v.usuario_id
  WHERE v.estado_final <> ALL (ARRAY['Eliminada'::text, 'En Progreso'::text])
UNION ALL
 SELECT h.id::text AS id,
    'Hidroser'::text AS modulo,
    h.lista_codigo AS tipo_registro,
    h.estado_final AS estado,
    COALESCE(NULLIF(hl.nombre, ''::text), 'Sin ubicación'::text) AS ubicacion,
    h.fecha_realizacion,
    h.correlativo AS numero_reporte,
    h.pdf_url,
    NULL::text AS pdf_certificado_url,
    COALESCE(NULLIF(h.quien_inspecciona, ''::text), u.nombre_completo::text) AS inspector_nombre,
    0 AS numero_seguimiento,
    h.usuario_id,
    NULL::uuid AS centro_id,
    NULL::uuid AS embarcacion_id,
    h.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM hidroser_inspecciones h
     LEFT JOIN hidroser_listas hl ON hl.codigo = h.lista_codigo
     LEFT JOIN usuarios u ON u.id = h.usuario_id
  WHERE (h.estado_final <> ALL (ARRAY['Eliminada'::text, 'En Progreso'::text])) AND (h.lista_codigo <> ALL (ARRAY['BUCEO_SAL_20M'::text, 'BUCEO_SAM_36M'::text]))
UNION ALL
 SELECT a.id::text AS id,
    'AST'::text AS modulo,
    'AST'::text AS tipo_registro,
    a.estado_final AS estado,
    COALESCE(NULLIF(a.centro_nombre, ''::text), NULLIF(a.contratista_nombre, ''::text), 'Sin ubicación'::text) AS ubicacion,
    a.fecha_realizacion,
    a.correlativo AS numero_reporte,
    a.pdf_url,
    NULL::text AS pdf_certificado_url,
    COALESCE(NULLIF(a.profesional, ''::text), u.nombre_completo::text) AS inspector_nombre,
    0 AS numero_seguimiento,
    a.usuario_id,
    a.centro_id,
    a.embarcacion_id,
    a.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM ast_informes a
     LEFT JOIN usuarios u ON u.id = a.usuario_id
  WHERE a.estado_final <> ALL (ARRAY['Eliminada'::text, 'En Progreso'::text])
UNION ALL
 SELECT b.id::text AS id,
    'Equipamiento de Buceo'::text AS modulo,
    b.lista_codigo AS tipo_registro,
    b.estado_final AS estado,
    COALESCE(NULLIF(bl.nombre, ''::text), 'Sin ubicación'::text) AS ubicacion,
    b.fecha_realizacion,
    b.correlativo AS numero_reporte,
    b.pdf_url,
    NULL::text AS pdf_certificado_url,
    COALESCE(NULLIF(b.quien_inspecciona, ''::text), u.nombre_completo::text) AS inspector_nombre,
    0 AS numero_seguimiento,
    b.usuario_id,
    NULL::uuid AS centro_id,
    NULL::uuid AS embarcacion_id,
    b.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM buceo_equipamiento_inspecciones b
     LEFT JOIN buceo_equipamiento_listas bl ON bl.codigo = b.lista_codigo
     LEFT JOIN usuarios u ON u.id = b.usuario_id
  WHERE b.estado_final <> ALL (ARRAY['Eliminada'::text, 'En Progreso'::text])
UNION ALL
 SELECT m.id::text AS id,
        CASE
            WHEN m.tipo_actividad = 'MERIEUX_EXTINTORES'::text THEN 'Merieux - Mantención de Extintores'::text
            ELSE 'Merieux - Registro de Visita'::text
        END AS modulo,
    COALESCE(m.checklist_tipo, m.tipo_actividad) AS tipo_registro,
    m.estado_final AS estado,
    COALESCE(NULLIF(m.area, ''::text), NULLIF(m.region, ''::text), 'Sin ubicación'::text) AS ubicacion,
    m.fecha_realizacion,
    m.correlativo AS numero_reporte,
    m.pdf_url,
    NULL::text AS pdf_certificado_url,
    COALESCE(NULLIF(m.profesional, ''::text), u.nombre_completo::text) AS inspector_nombre,
    0 AS numero_seguimiento,
    m.usuario_id,
    NULL::uuid AS centro_id,
    NULL::uuid AS embarcacion_id,
    m.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM merieux_visitas m
     LEFT JOIN usuarios u ON u.id = m.usuario_id
  WHERE (m.estado_final <> ALL (ARRAY['Eliminada'::text, 'En Progreso'::text])) AND m.eliminado = false
UNION ALL
 SELECT i.id::text AS id,
    c.nombre AS modulo,
    c.checklist_key AS tipo_registro,
    i.estado_final AS estado,
    COALESCE(NULLIF(i.campos_extra ->> 'obra_faena'::text, ''::text), 'Sin ubicación'::text) AS ubicacion,
    i.fecha_realizacion,
    i.correlativo AS numero_reporte,
    i.pdf_url,
    NULL::text AS pdf_certificado_url,
    COALESCE(NULLIF(i.quien_inspecciona, ''::text), u.nombre_completo::text) AS inspector_nombre,
    0 AS numero_seguimiento,
    i.usuario_id,
    NULL::uuid AS centro_id,
    NULL::uuid AS embarcacion_id,
    i.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM checklist_inspecciones i
     JOIN checklists c ON c.checklist_key = i.checklist_key
     LEFT JOIN usuarios u ON u.id = i.usuario_id
  WHERE (i.estado_final <> ALL (ARRAY['Eliminada'::text, 'En Progreso'::text, 'Borrador'::text])) AND i.eliminado = false
UNION ALL
 SELECT r.id::text AS id,
    'Registro de inmersiones'::text AS modulo,
    'REGISTRO_INMERSIONES'::text AS tipo_registro,
    r.estado_final AS estado,
    COALESCE(NULLIF(r.centro_nombre, ''::text), 'Sin ubicación'::text) AS ubicacion,
    r.fecha_realizacion,
    r.correlativo AS numero_reporte,
    r.pdf_url,
    NULL::text AS pdf_certificado_url,
    u.nombre_completo::text AS inspector_nombre,
    0 AS numero_seguimiento,
    r.usuario_id,
    r.centro_id,
    NULL::uuid AS embarcacion_id,
    r.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    NULL::jsonb AS detalle
   FROM registros_inmersion r
     LEFT JOIN usuarios u ON u.id = r.usuario_id
  WHERE r.estado_final <> ALL (ARRAY['Eliminada'::text, 'Borrador'::text])
UNION ALL
 SELECT f.id::text AS id,
    'Lavado de redes'::text AS modulo,
    'LAVADO_REDES'::text AS tipo_registro,
    f.estado_final AS estado,
    COALESCE(NULLIF(f.centro_nombre, ''::text), 'Sin ubicación'::text) AS ubicacion,
    -- Fecha del trabajo con su hora de ingreso, tal como se escribieron (igual que el resto de los módulos).
    (f.fecha_realizacion + COALESCE(f.hora_ingreso, '00:00')::time) AT TIME ZONE 'UTC' AS fecha_realizacion,
    f.correlativo AS numero_reporte,
    f.pdf_url,
    NULL::text AS pdf_certificado_url,
    -- La cuenta puede ser compartida: la persona es quien firma por el servicio.
    COALESCE(NULLIF(f.firma_servicio_nombre, ''::text), u.nombre_completo::text) AS inspector_nombre,
    0 AS numero_seguimiento,
    f.usuario_id,
    NULL::uuid AS centro_id,
    NULL::uuid AS embarcacion_id,
    f.empresa_id,
    false AS es_pre_zarpe,
    NULL::text AS formato_informe,
    NULL::uuid AS area_id,
    (SELECT jsonb_build_object(
        'total_m2', f.total_m2,
        'peceras', count(*) FILTER (WHERE d.tipo_red = 'PECERA'),
        'loberas', count(*) FILTER (WHERE d.tipo_red = 'LOBERA'),
        'otras', count(*) FILTER (WHERE d.tipo_red = 'OTRA'))
       FROM public.lavado_redes_detalle d WHERE d.ficha_id = f.id) AS detalle
   FROM public.lavado_redes_fichas f
     LEFT JOIN public.usuarios u ON u.id = f.usuario_id
  WHERE f.estado_final = 'Finalizado'::text;

-- Igual que hoy: la vista solo se lee mediante historial_autorizado().
REVOKE ALL ON public.historial_unificado FROM anon, authenticated;

CREATE FUNCTION public.historial_autorizado(p_empresa_id uuid DEFAULT NULL::uuid, p_usuario_id uuid DEFAULT NULL::uuid,
  p_centro_id uuid DEFAULT NULL::uuid, p_modulo text DEFAULT NULL::text)
RETURNS TABLE(id text, modulo text, tipo_registro text, estado text, ubicacion text, fecha_realizacion timestamptz,
  numero_reporte text, pdf_url text, pdf_certificado_url text, inspector_nombre text, numero_seguimiento integer,
  usuario_id uuid, centro_id uuid, embarcacion_id uuid, empresa_id uuid, es_pre_zarpe boolean, formato_informe text,
  area_id uuid, empresa_nombre text, detalle jsonb)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT h.id, h.modulo, h.tipo_registro, h.estado, h.ubicacion, h.fecha_realizacion, h.numero_reporte,
         h.pdf_url, h.pdf_certificado_url, h.inspector_nombre, h.numero_seguimiento, h.usuario_id,
         h.centro_id, h.embarcacion_id, h.empresa_id, h.es_pre_zarpe, h.formato_informe, h.area_id, e.nombre, h.detalle
  FROM public.historial_unificado h
  LEFT JOIN public.empresas e ON e.id = h.empresa_id
  WHERE h.estado NOT IN ('Eliminada', 'En Progreso', 'Borrador')
    AND (p_empresa_id IS NULL OR h.empresa_id = p_empresa_id)
    AND (p_centro_id IS NULL OR h.centro_id = p_centro_id)
    AND (p_modulo IS NULL OR h.modulo = p_modulo)
    AND (p_usuario_id IS NULL OR h.usuario_id = p_usuario_id)
    AND (public.is_superadmin_user()
      OR (public.is_admin_user() AND p_empresa_id IS NOT NULL
          AND public.user_has_empresa(p_empresa_id) AND h.empresa_id = p_empresa_id)
      OR (NOT public.is_admin_user() AND h.usuario_id = auth.uid()))
  ORDER BY h.fecha_realizacion DESC;
$function$;
GRANT EXECUTE ON FUNCTION public.historial_autorizado(uuid, uuid, uuid, text) TO anon, authenticated, service_role;

-- 1.8 Habilitar solo en Servimaf (prueba).
INSERT INTO public.empresa_modulos (empresa_id, modulo_key, habilitado, orden)
SELECT e.id, 'LAVADO_REDES', true, 22 FROM public.empresas e WHERE e.nombre = 'Servimaf'
ON CONFLICT (empresa_id, modulo_key) DO UPDATE SET habilitado = true;

COMMIT;

-- 2. VERIFICAR
-- Esperado: 3 tablas con rls = true y 2 politicas cada una.
SELECT c.relname, c.relrowsecurity AS rls, (SELECT count(*) FROM pg_policies p WHERE p.tablename = c.relname) AS politicas
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relname IN ('lavado_redes_fichas', 'lavado_redes_operarios', 'lavado_redes_detalle');
-- Esperado: los mismos modulos y cantidades que antes.
SELECT modulo, count(*) FROM public.historial_unificado GROUP BY 1 ORDER BY 1;
-- Esperado: Servimaf, habilitado = true.
SELECT e.nombre, m.habilitado FROM public.empresa_modulos m JOIN public.empresas e ON e.id = m.empresa_id
WHERE m.modulo_key = 'LAVADO_REDES';
