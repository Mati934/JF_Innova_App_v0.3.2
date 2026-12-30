-- =============================================================================
-- TICKETS AST HISTORICOS (backfill) v1  ·  2026-11-29
-- Crea los tickets de los hallazgos de AST finalizados desde 2026-08-31 (mismo
-- corte que los tickets de inspeccion), solo en empresas con TICKETS habilitado.
-- Un ticket por hallazgo real. Se agrupan como repeticion SOLO los casos obvios:
--   a) mismo servicio (contratista) + misma embarcacion + mismo titulo
--      normalizado (sin tildes, mayusculas ni puntuacion), o
--   b) el detalle dice "pendiente informe N" -> mismo N° de hallazgo del AST N
--      del mismo servicio.
-- Los hallazgos vacios (sin titulo ni detalle) no generan ticket. Al final marca
-- tickets_generados_at en esos AST para que la app no los vuelva a procesar.
-- Requiere supabase_migration_tickets_ast_v1.sql aplicado.
-- Ejecutar MANUALMENTE. Reejecutable: si (solo toma hallazgos sin item AST y
-- AST con tickets_generados_at NULL; la segunda vez no hace nada).
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA: vista previa. Esperado (2026-11-29): items 66, tickets 60,
--    repeticiones 6 (AST-0659#1..4 -> AST-0655, 0603#1 -> 0598#1, 0570#1 -> 0562#1).
WITH base AS (
  SELECT h.id, h.informe_id, h.numero, h.titulo, h.detalle,
         i.empresa_id, i.contratista_id, i.embarcacion_id, i.correlativo, i.fecha_realizacion,
         btrim(regexp_replace(lower(translate(coalesce(nullif(btrim(h.titulo), ''), h.detalle, ''),
               'áéíóúüñÁÉÍÓÚÜÑ', 'aeiouunaeiouun')), '[^a-z0-9]+', ' ', 'g')) AS norm,
         substring(lower(coalesce(h.detalle, '') || ' ' || coalesce(h.titulo, ''))
                   FROM 'pendiente\s+(?:del?\s+)?informe\s+(?:n\S*\s*)?(\d+)') AS ref_num
  FROM public.ast_hallazgos h
  JOIN public.ast_informes i ON i.id = h.informe_id
  JOIN public.empresa_modulos m
    ON m.empresa_id = i.empresa_id AND m.modulo_key = 'TICKETS' AND m.habilitado
  WHERE i.estado_final = 'En Seguimiento'
    AND i.fecha_realizacion >= '2026-08-31'
    AND i.tickets_generados_at IS NULL
    AND i.usuario_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.ticket_items ti
                    WHERE ti.origen_item = 'AST_HALLAZGO' AND ti.referencia_id = h.id)
), e AS (
  SELECT b.*, first_value(b.id) OVER (
           PARTITION BY b.empresa_id, b.contratista_id,
                        coalesce(b.embarcacion_id, '00000000-0000-0000-0000-000000000000'::uuid), b.norm
           ORDER BY b.fecha_realizacion, b.correlativo, b.numero) AS exact_root
  FROM base b WHERE b.norm <> ''
), r1 AS (
  SELECT e.*, coalesce(p.exact_root, e.exact_root) AS root1
  FROM e
  LEFT JOIN LATERAL (
    SELECT x.exact_root FROM e x
    WHERE e.ref_num IS NOT NULL AND x.empresa_id = e.empresa_id
      AND x.contratista_id IS NOT DISTINCT FROM e.contratista_id
      AND x.numero = e.numero AND x.informe_id <> e.informe_id
      AND x.correlativo ~ ('-0*' || e.ref_num || '$')
      AND x.fecha_realizacion <= e.fecha_realizacion
    ORDER BY x.fecha_realizacion DESC LIMIT 1) p ON true
), r2 AS (
  SELECT r1.*, coalesce((SELECT y.root1 FROM r1 y WHERE y.id = r1.root1), r1.root1) AS root_id
  FROM r1
)
SELECT count(*) AS items, count(DISTINCT root_id) AS tickets,
       count(*) FILTER (WHERE id <> root_id) AS repeticiones
FROM r2;

-- 1. CAMBIO
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                 WHERE table_schema = 'public' AND table_name = 'tickets'
                   AND column_name = 'ast_hallazgo_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns
                    WHERE table_schema = 'public' AND table_name = 'ast_informes'
                      AND column_name = 'tickets_generados_at') THEN
    RAISE EXCEPTION 'TKAST-BF-001: falta aplicar supabase_migration_tickets_ast_v1.sql';
  END IF;
END $$;

-- 1.1 Hallazgos elegibles con su raiz (primer hallazgo del grupo).
CREATE TEMP TABLE _ast_bf ON COMMIT DROP AS
WITH base AS (
  SELECT h.id, h.informe_id, h.numero, h.titulo, h.detalle, h.foto_path,
         i.empresa_id, i.contratista_id, i.embarcacion_id, i.area_id, i.centro_id,
         i.usuario_id, i.correlativo, i.fecha_realizacion,
         btrim(regexp_replace(lower(translate(coalesce(nullif(btrim(h.titulo), ''), h.detalle, ''),
               'áéíóúüñÁÉÍÓÚÜÑ', 'aeiouunaeiouun')), '[^a-z0-9]+', ' ', 'g')) AS norm,
         substring(lower(coalesce(h.detalle, '') || ' ' || coalesce(h.titulo, ''))
                   FROM 'pendiente\s+(?:del?\s+)?informe\s+(?:n\S*\s*)?(\d+)') AS ref_num
  FROM public.ast_hallazgos h
  JOIN public.ast_informes i ON i.id = h.informe_id
  JOIN public.empresa_modulos m
    ON m.empresa_id = i.empresa_id AND m.modulo_key = 'TICKETS' AND m.habilitado
  WHERE i.estado_final = 'En Seguimiento'
    AND i.fecha_realizacion >= '2026-08-31'
    AND i.tickets_generados_at IS NULL
    AND i.usuario_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.ticket_items ti
                    WHERE ti.origen_item = 'AST_HALLAZGO' AND ti.referencia_id = h.id)
), e AS (
  SELECT b.*, first_value(b.id) OVER (
           PARTITION BY b.empresa_id, b.contratista_id,
                        coalesce(b.embarcacion_id, '00000000-0000-0000-0000-000000000000'::uuid), b.norm
           ORDER BY b.fecha_realizacion, b.correlativo, b.numero) AS exact_root
  FROM base b WHERE b.norm <> ''
), r1 AS (
  SELECT e.*, coalesce(p.exact_root, e.exact_root) AS root1
  FROM e
  LEFT JOIN LATERAL (
    SELECT x.exact_root FROM e x
    WHERE e.ref_num IS NOT NULL AND x.empresa_id = e.empresa_id
      AND x.contratista_id IS NOT DISTINCT FROM e.contratista_id
      AND x.numero = e.numero AND x.informe_id <> e.informe_id
      AND x.correlativo ~ ('-0*' || e.ref_num || '$')
      AND x.fecha_realizacion <= e.fecha_realizacion
    ORDER BY x.fecha_realizacion DESC LIMIT 1) p ON true
)
SELECT r1.*, coalesce((SELECT y.root1 FROM r1 y WHERE y.id = r1.root1), r1.root1) AS root_id
FROM r1;

ALTER TABLE _ast_bf ADD COLUMN orden INT;
UPDATE _ast_bf b SET orden = o.rn - 1
FROM (SELECT id, row_number() OVER (PARTITION BY root_id
             ORDER BY fecha_realizacion, correlativo, numero) AS rn FROM _ast_bf) o
WHERE o.id = b.id;

-- 1.2 Un ticket por raiz. Contexto = ultima ocurrencia. Si la raiz ya tiene
--     ticket (p. ej. la app lo creo y fallo su item), se reutiliza; si ese
--     ticket fue eliminado, la raiz se respeta y no se carga.
CREATE TEMP TABLE _ast_bf_tk ON COMMIT DROP AS
SELECT DISTINCT ON (b.root_id)
       b.root_id, coalesce(t.id, gen_random_uuid()) AS ticket_id,
       (t.id IS NULL) AS nuevo,
       b.empresa_id, b.area_id, b.centro_id, b.embarcacion_id, b.contratista_id,
       b.correlativo AS ultimo_correlativo, b.informe_id AS ultimo_informe_id
FROM _ast_bf b
LEFT JOIN public.tickets t ON t.ast_hallazgo_id = b.root_id
WHERE t.id IS NULL OR t.eliminado = false
ORDER BY b.root_id, b.fecha_realizacion DESC, b.correlativo DESC, b.numero DESC;

INSERT INTO public.tickets (
  id, empresa_id, origen, tipo_ticket, tipo_inspeccion, numero_informe,
  area_id, centro_id, embarcacion_id, contratista_id, asunto,
  generado_por_id, estado, ast_informe_id, ast_hallazgo_id,
  campos_extra_json, created_at, updated_at)
SELECT tk.ticket_id, tk.empresa_id, 'AST', 'REVISION_OBSERVACIONES', 'AST',
       tk.ultimo_correlativo, tk.area_id, tk.centro_id, tk.embarcacion_id,
       tk.contratista_id,
       left(coalesce(nullif(btrim(r.titulo), ''), btrim(r.detalle)), 120),
       r.usuario_id, 'ABIERTO', tk.ultimo_informe_id, tk.root_id,
       jsonb_build_object('carga', 'BACKFILL_AST_2026_11_29'),
       r.fecha_realizacion, now()
FROM _ast_bf_tk tk
JOIN _ast_bf r ON r.id = tk.root_id
WHERE tk.nuevo;

-- 1.3 Un item por ocurrencia.
INSERT INTO public.ticket_items (
  id, ticket_id, origen_item, referencia_id, descripcion, pregunta,
  foto_original_url, categoria, numero_pregunta, orden, created_at)
SELECT gen_random_uuid(), tk.ticket_id, 'AST_HALLAZGO', b.id,
       coalesce(nullif(btrim(b.detalle), ''), 'Sin detalle del hallazgo.'),
       nullif(btrim(b.titulo), ''),
       CASE WHEN b.foto_path ~* '^https?://' THEN b.foto_path END,
       coalesce(b.correlativo, 'AST'), b.numero, b.orden, b.fecha_realizacion
FROM _ast_bf b
JOIN _ast_bf_tk tk ON tk.root_id = b.root_id;

-- 1.4 Historial de las repeticiones (trazabilidad).
INSERT INTO public.ticket_historial_tomas (id, ticket_id, usuario_id, accion, comentario, created_at)
SELECT gen_random_uuid(), tk.ticket_id, b.usuario_id, 'NUEVA_OCURRENCIA',
       'Nueva detección en ' || coalesce(b.correlativo, 'AST') ||
       ' (carga histórica: mismo hallazgo detectado automáticamente).',
       b.fecha_realizacion
FROM _ast_bf b
JOIN _ast_bf_tk tk ON tk.root_id = b.root_id
WHERE b.id <> b.root_id;

-- 1.5 Vinculo en el hallazgo repetido.
UPDATE public.ast_hallazgos h
SET repite_hallazgo_id = b.root_id, vinculo_tipo = 'AUTOMATICO'
FROM _ast_bf b
WHERE h.id = b.id AND b.id <> b.root_id AND h.repite_hallazgo_id IS NULL;

-- 1.6 Marcar procesados todos los AST del periodo (tambien los sin hallazgos).
UPDATE public.ast_informes i
SET tickets_generados_at = now()
WHERE i.estado_final = 'En Seguimiento'
  AND i.fecha_realizacion >= '2026-08-31'
  AND i.tickets_generados_at IS NULL
  AND EXISTS (SELECT 1 FROM public.empresa_modulos m
              WHERE m.empresa_id = i.empresa_id AND m.modulo_key = 'TICKETS' AND m.habilitado);

DO $$
DECLARE v_sin_item INT; v_huerfanos INT;
BEGIN
  SELECT count(*) INTO v_sin_item
  FROM public.tickets t
  WHERE t.origen = 'AST'
    AND NOT EXISTS (SELECT 1 FROM public.ticket_items ti WHERE ti.ticket_id = t.id);
  IF v_sin_item > 0 THEN
    RAISE EXCEPTION 'TKAST-BF-002: % tickets AST quedarian sin items', v_sin_item;
  END IF;
  -- Ningun hallazgo cargable quedo sin item (salvo raices con ticket eliminado).
  SELECT count(*) INTO v_huerfanos
  FROM _ast_bf b
  WHERE NOT EXISTS (SELECT 1 FROM public.ticket_items ti
                    WHERE ti.origen_item = 'AST_HALLAZGO' AND ti.referencia_id = b.id)
    AND NOT EXISTS (SELECT 1 FROM public.tickets t
                    WHERE t.ast_hallazgo_id = b.root_id AND t.eliminado);
  IF v_huerfanos > 0 THEN
    RAISE EXCEPTION 'TKAST-BF-003: % hallazgos quedarian sin item', v_huerfanos;
  END IF;
END $$;

COMMIT;

-- 2. SOLO LECTURA: verificar. Esperado: tickets 60, items 66, repetidos 6,
--    0 AST del periodo sin marcar.
SELECT
  (SELECT count(*) FROM public.tickets
    WHERE origen = 'AST' AND campos_extra_json->>'carga' = 'BACKFILL_AST_2026_11_29') AS tickets,
  (SELECT count(*) FROM public.ticket_items ti JOIN public.tickets t ON t.id = ti.ticket_id
    WHERE t.campos_extra_json->>'carga' = 'BACKFILL_AST_2026_11_29') AS items,
  (SELECT count(*) FROM public.ast_hallazgos WHERE vinculo_tipo = 'AUTOMATICO') AS repetidos,
  (SELECT count(*) FROM public.ast_informes i
    JOIN public.empresa_modulos m ON m.empresa_id = i.empresa_id
     AND m.modulo_key = 'TICKETS' AND m.habilitado
    WHERE i.estado_final = 'En Seguimiento' AND i.fecha_realizacion >= '2026-08-31'
      AND i.tickets_generados_at IS NULL) AS ast_sin_marcar;

SELECT t.codigo_ticket, t.numero_informe, t.asunto, count(ti.id) AS ocurrencias
FROM public.tickets t JOIN public.ticket_items ti ON ti.ticket_id = t.id
WHERE t.campos_extra_json->>'carga' = 'BACKFILL_AST_2026_11_29'
GROUP BY t.id HAVING count(ti.id) > 1
ORDER BY t.codigo_ticket;
