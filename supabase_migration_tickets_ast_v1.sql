-- =============================================================================
-- TICKETS POR HALLAZGO AST v1  ·  2026-11-29
-- Los hallazgos de AST generan tickets, uno por hallazgo REAL: si el mismo
-- hallazgo se repite en otro AST (otro dia), se suma como item/ocurrencia al
-- mismo ticket. La repeticion la marca el auditor en la app
-- (ast_hallazgos.repite_hallazgo_id) o, si se le olvida, la app la detecta por
-- titulo parecido al sincronizar (vinculo_tipo = 'AUTOMATICO').
-- Solo agrega (columnas nullable, valores nuevos en checks, indices). No cambia
-- el significado de hallazgo_id / inspeccion_id (siguen siendo de inspecciones).
-- Ejecutar MANUALMENTE y ANTES de publicar la app que lo usa.
-- Reejecutable: si (IF NOT EXISTS / DROP CONSTRAINT IF EXISTS + ADD).
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA
-- Esperado: tickets_origen_check = CHECK ((origen = ANY (ARRAY['INSPECCION'::text, 'SOLICITUD'::text])))
--           ticket_items_origen_item_check = ... 'RESPUESTA_INSPECCION','FOTO_OBSERVACION','MANUAL'
--           chk_solicitud_motivo = CHECK (((origen = 'INSPECCION'::text) OR ...)) NOT VALID
SELECT conrelid::regclass AS tabla, conname, pg_get_constraintdef(oid)
FROM pg_constraint
WHERE conname IN ('tickets_origen_check', 'ticket_items_origen_item_check',
                  'chk_solicitud_motivo', 'ast_hallazgos_vinculo_tipo_check');

-- Esperado: 0 filas (columnas nuevas aun no existen).
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'public'
  AND ((table_name = 'tickets' AND column_name IN ('ast_informe_id', 'ast_hallazgo_id'))
    OR (table_name = 'ast_hallazgos' AND column_name IN ('repite_hallazgo_id', 'vinculo_tipo'))
    OR (table_name = 'ast_informes' AND column_name = 'tickets_generados_at'));

-- Esperado: 0 (no hay tickets ni items AST todavia).
SELECT
  (SELECT count(*) FROM public.tickets WHERE origen = 'AST') AS tickets_ast,
  (SELECT count(*) FROM public.ticket_items WHERE origen_item = 'AST_HALLAZGO') AS items_ast;

-- 1. CAMBIO
BEGIN;

-- 1.1 tickets: origen AST y referencias al AST.
ALTER TABLE public.tickets
  ADD COLUMN IF NOT EXISTS ast_informe_id UUID
    REFERENCES public.ast_informes(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS ast_hallazgo_id UUID
    REFERENCES public.ast_hallazgos(id) ON DELETE SET NULL;

COMMENT ON COLUMN public.tickets.ast_informe_id IS
  'AST de la ultima ocurrencia del hallazgo (origen = AST).';
COMMENT ON COLUMN public.tickets.ast_hallazgo_id IS
  'Primer ast_hallazgos que origino el ticket (origen = AST). Unico.';

ALTER TABLE public.tickets DROP CONSTRAINT IF EXISTS tickets_origen_check;
ALTER TABLE public.tickets
  ADD CONSTRAINT tickets_origen_check
  CHECK (origen = ANY (ARRAY['INSPECCION'::text, 'SOLICITUD'::text, 'AST'::text]));

-- Las solicitudes exigen motivo; los automaticos (inspeccion y AST) no.
-- Se mantiene NOT VALID como estaba (hay solicitudes viejas sin motivo).
ALTER TABLE public.tickets DROP CONSTRAINT IF EXISTS chk_solicitud_motivo;
ALTER TABLE public.tickets
  ADD CONSTRAINT chk_solicitud_motivo
  CHECK ((origen = ANY (ARRAY['INSPECCION'::text, 'AST'::text]))
         OR (NULLIF(btrim(motivo), ''::text) IS NOT NULL)) NOT VALID;

-- Un hallazgo AST de origen genera a lo mas UN ticket (aunque se cierre o se
-- elimine): un reintento del sync nunca crea otro.
CREATE UNIQUE INDEX IF NOT EXISTS uq_tickets_ast_hallazgo
  ON public.tickets (ast_hallazgo_id)
  WHERE ast_hallazgo_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_tickets_ast_informe
  ON public.tickets (ast_informe_id)
  WHERE ast_informe_id IS NOT NULL;

-- 1.2 ticket_items: item de hallazgo AST (una ocurrencia = un item).
ALTER TABLE public.ticket_items DROP CONSTRAINT IF EXISTS ticket_items_origen_item_check;
ALTER TABLE public.ticket_items
  ADD CONSTRAINT ticket_items_origen_item_check
  CHECK (origen_item = ANY (ARRAY['RESPUESTA_INSPECCION'::text, 'FOTO_OBSERVACION'::text,
                                  'MANUAL'::text, 'AST_HALLAZGO'::text]));

-- Cada ast_hallazgos queda en un solo ticket (idempotencia del sync).
CREATE UNIQUE INDEX IF NOT EXISTS uq_ticket_items_ast_hallazgo
  ON public.ticket_items (referencia_id)
  WHERE origen_item = 'AST_HALLAZGO' AND referencia_id IS NOT NULL;

-- 1.3 ast_hallazgos: vinculo con el hallazgo que repite.
-- Sin FK a proposito: el auditor puede vincular offline un hallazgo de otro AST
-- suyo que todavia no sube; con FK el upsert fallaria segun el orden del sync.
ALTER TABLE public.ast_hallazgos
  ADD COLUMN IF NOT EXISTS repite_hallazgo_id UUID,
  ADD COLUMN IF NOT EXISTS vinculo_tipo TEXT;

ALTER TABLE public.ast_hallazgos DROP CONSTRAINT IF EXISTS ast_hallazgos_vinculo_tipo_check;
ALTER TABLE public.ast_hallazgos
  ADD CONSTRAINT ast_hallazgos_vinculo_tipo_check
  CHECK (vinculo_tipo IS NULL
         OR vinculo_tipo = ANY (ARRAY['MANUAL'::text, 'SUGERENCIA'::text,
                                      'AUTOMATICO'::text, 'DESCARTADO'::text]));

COMMENT ON COLUMN public.ast_hallazgos.repite_hallazgo_id IS
  'ast_hallazgos anterior del que este es repeticion (mismo hallazgo, otro dia).';
COMMENT ON COLUMN public.ast_hallazgos.vinculo_tipo IS
  'MANUAL (eligio "Repetir hallazgo pendiente"), SUGERENCIA (acepto la sugerencia), '
  'AUTOMATICO (detectado por titulo al sincronizar), DESCARTADO (dijo que no es el mismo).';

CREATE INDEX IF NOT EXISTS idx_ast_hallazgos_repite
  ON public.ast_hallazgos (repite_hallazgo_id)
  WHERE repite_hallazgo_id IS NOT NULL;

-- 1.4 ast_informes: marca de tickets ya generados.
ALTER TABLE public.ast_informes
  ADD COLUMN IF NOT EXISTS tickets_generados_at TIMESTAMPTZ;

COMMENT ON COLUMN public.ast_informes.tickets_generados_at IS
  'Cuando se generaron/reconciliaron los tickets de sus hallazgos. NULL = pendiente.';

COMMIT;

-- 2. SOLO LECTURA: verificar
-- Esperado: 5 filas (las columnas nuevas).
SELECT table_name, column_name, data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND ((table_name = 'tickets' AND column_name IN ('ast_informe_id', 'ast_hallazgo_id'))
    OR (table_name = 'ast_hallazgos' AND column_name IN ('repite_hallazgo_id', 'vinculo_tipo'))
    OR (table_name = 'ast_informes' AND column_name = 'tickets_generados_at'))
ORDER BY table_name, column_name;

-- Esperado: los checks incluyen 'AST' / 'AST_HALLAZGO' / los 4 vinculo_tipo.
SELECT conrelid::regclass AS tabla, conname, pg_get_constraintdef(oid)
FROM pg_constraint
WHERE conname IN ('tickets_origen_check', 'ticket_items_origen_item_check',
                  'chk_solicitud_motivo', 'ast_hallazgos_vinculo_tipo_check');

-- Esperado: uq_tickets_ast_hallazgo, idx_tickets_ast_informe,
--           uq_ticket_items_ast_hallazgo, idx_ast_hallazgos_repite.
SELECT tablename, indexname
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN ('uq_tickets_ast_hallazgo', 'idx_tickets_ast_informe',
                    'uq_ticket_items_ast_hallazgo', 'idx_ast_hallazgos_repite');
