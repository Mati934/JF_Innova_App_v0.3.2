-- =============================================================================
-- LAVADO DE REDES v2: HISTORIAL POR TIPO Y LAVADO  ·  2026-12-30
-- Agrega `grupos` al jsonb `detalle` del Historial (solo la rama de lavado de redes): cuantas redes de cada tipo y con
-- que se lavaron. Ej.: [{"tipo": "PECERA", "metodo": "Disco", "n": 2}]. Parte de la definicion real de la vista, asi las
-- demas ramas quedan identicas, y se cancela solo si algun registro cambia. No toca tablas ni datos ni permisos.
-- Reejecutable: si. Requiere v1. Pasos: 0 (solo lectura) -> 1 (cambio) -> 2 (verificar).
-- APLICADO en la base real el 2026-12-30 (Historial identico salvo `grupos`; permisos sin cambios).
-- =============================================================================

-- 0. SOLO LECTURA. Esperado: false la primera vez.
SELECT position('''grupos''' IN pg_get_viewdef('public.historial_unificado'::regclass)) > 0 AS ya_aplicado;

-- 1. CAMBIO (un solo bloque: si algo falla, no queda nada a medias)
DO $mig$
DECLARE
  def TEXT := rtrim(pg_get_viewdef('public.historial_unificado'::regclass), '; ');
  viejo CONSTANT TEXT := $t$'otras', count(*) FILTER (WHERE (d.tipo_red = 'OTRA'::text)))$t$;
  nuevo CONSTANT TEXT := $t$'otras', count(*) FILTER (WHERE (d.tipo_red = 'OTRA'::text)),
        'grupos', (SELECT jsonb_agg(jsonb_build_object('tipo', g.tipo_red, 'metodo', g.metodo, 'n', g.n) ORDER BY g.orden)
           FROM (SELECT x.tipo_red, x.metodo, count(*) AS n, min(x.orden) AS orden
                   FROM (SELECT r.tipo_red, r.orden, CASE r.metodo WHEN 'DISCO' THEN 'Disco' WHEN 'LANZA' THEN 'Lanza'
                                ELSE COALESCE(NULLIF(btrim(r.metodo_otro), ''), 'Otro') END AS metodo
                           FROM public.lavado_redes_detalle r WHERE r.ficha_id = f.id) x
                  GROUP BY x.tipo_red, x.metodo) g))$t$;
  antes TEXT;
  despues TEXT;
BEGIN
  IF position('''grupos''' IN def) > 0 THEN
    RAISE NOTICE 'Ya estaba aplicado';
    RETURN;
  END IF;
  IF (length(def) - length(replace(def, viejo, ''))) <> length(viejo) THEN
    RAISE EXCEPTION 'LR2_VISTA_DISTINTA: la rama de lavado de redes no es la esperada';
  END IF;

  SELECT md5(string_agg(to_jsonb(h)::text, '|' ORDER BY h.modulo, h.id)) INTO antes FROM public.historial_unificado h;
  EXECUTE 'CREATE OR REPLACE VIEW public.historial_unificado AS ' || replace(def, viejo, nuevo);
  SELECT md5(string_agg((to_jsonb(h) || CASE WHEN h.detalle IS NULL THEN '{}'::jsonb
                           ELSE jsonb_build_object('detalle', h.detalle - 'grupos') END)::text, '|' ORDER BY h.modulo, h.id))
    INTO despues FROM public.historial_unificado h;
  IF antes IS DISTINCT FROM despues THEN
    RAISE EXCEPTION 'LR2_HISTORIAL_CAMBIO: el Historial no quedo identico';
  END IF;

  IF EXISTS (SELECT 1 FROM public.historial_unificado h WHERE h.tipo_registro = 'LAVADO_REDES'
              AND (SELECT sum((g ->> 'n')::int) FROM jsonb_array_elements(h.detalle -> 'grupos') g)
                  IS DISTINCT FROM (SELECT count(*) FROM public.lavado_redes_detalle d WHERE d.ficha_id::text = h.id)) THEN
    RAISE EXCEPTION 'LR2_GRUPOS: los grupos no suman las redes de la ficha';
  END IF;
END $mig$;

-- 2. VERIFICAR. Esperado: true, 19 columnas, sin permisos para anon ni authenticated.
SELECT position('''grupos''' IN pg_get_viewdef('public.historial_unificado'::regclass)) > 0 AS aplicado,
  (SELECT count(*) FROM pg_attribute WHERE attrelid = 'public.historial_unificado'::regclass AND attnum > 0) AS columnas,
  has_table_privilege('anon', 'public.historial_unificado', 'SELECT') AS anon_lee,
  has_table_privilege('authenticated', 'public.historial_unificado', 'SELECT') AS auth_lee;
SELECT numero_reporte, detalle FROM public.historial_unificado WHERE tipo_registro = 'LAVADO_REDES';
