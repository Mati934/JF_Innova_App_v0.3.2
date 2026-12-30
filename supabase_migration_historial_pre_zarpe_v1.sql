-- =============================================================================
-- HISTORIAL: PRE ZARPE Y PAUTA  ·  2026-12-08
-- Agrega al final de la vista historial_unificado las columnas es_pre_zarpe, formato_informe y area_id (solo las
-- inspecciones las llenan: área del centro o, sin centro, la de actividades.area_id; el resto, false / NULL)
-- y muestra "Sin centro (pre zarpe)" como ubicación. Así el filtro por área del historial incluye el pre zarpe.
-- historial_autorizado hacía SELECT h.*: se recrea con la lista de columnas explícita y las dos nuevas
-- (cambia su tipo de retorno, por eso DROP + CREATE, con los mismos permisos).
-- Nadie más depende de la vista (revisado 2026-12-08); el dashboard no la usa.
-- Ejecutar MANUALMENTE. Reejecutable: sí. Pasos: 0 -> 1 (BEGIN..COMMIT) -> 2.
-- =============================================================================

-- 0. SOLO LECTURA. Esperado: 15 columnas (o 18 si ya se aplicó).
select count(*) from pg_attribute where attrelid = 'public.historial_unificado'::regclass and attnum > 0;

-- 1. CAMBIO
BEGIN;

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
    COALESCE(c.area_id, a.area_id) AS area_id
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
    NULL::uuid AS area_id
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
    NULL::uuid AS area_id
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
    NULL::uuid AS area_id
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
    NULL::uuid AS area_id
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
    NULL::uuid AS area_id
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
    NULL::uuid AS area_id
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
    NULL::uuid AS area_id
   FROM registros_inmersion r
     LEFT JOIN usuarios u ON u.id = r.usuario_id
  WHERE r.estado_final <> ALL (ARRAY['Eliminada'::text, 'Borrador'::text]);

CREATE FUNCTION public.historial_autorizado(
  p_empresa_id uuid DEFAULT NULL::uuid,
  p_usuario_id uuid DEFAULT NULL::uuid,
  p_centro_id uuid DEFAULT NULL::uuid,
  p_modulo text DEFAULT NULL::text)
 RETURNS TABLE(id text, modulo text, tipo_registro text, estado text, ubicacion text,
   fecha_realizacion timestamp with time zone, numero_reporte text, pdf_url text, pdf_certificado_url text,
   inspector_nombre text, numero_seguimiento integer, usuario_id uuid, centro_id uuid, embarcacion_id uuid,
   empresa_id uuid, es_pre_zarpe boolean, formato_informe text, area_id uuid, empresa_nombre text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT h.id, h.modulo, h.tipo_registro, h.estado, h.ubicacion, h.fecha_realizacion, h.numero_reporte,
         h.pdf_url, h.pdf_certificado_url, h.inspector_nombre, h.numero_seguimiento, h.usuario_id,
         h.centro_id, h.embarcacion_id, h.empresa_id, h.es_pre_zarpe, h.formato_informe, h.area_id, e.nombre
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

COMMIT;

-- 2. SOLO LECTURA. Esperado: 18 columnas en la vista; la RPC devuelve es_pre_zarpe, formato_informe y area_id.
select count(*) from pg_attribute where attrelid = 'public.historial_unificado'::regclass and attnum > 0;
select pg_get_function_result('public.historial_autorizado(uuid,uuid,uuid,text)'::regprocedure);
