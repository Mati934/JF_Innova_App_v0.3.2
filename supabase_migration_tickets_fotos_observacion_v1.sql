-- =============================================================================
-- TICKETS DE FOTOS CON OBSERVACION: continuidad entre inspecciones v1 · 2026-11-29
-- Hoy cada inspeccion crea sus tickets de "fotos con observacion" aunque la
-- misma observacion se repita dias seguidos (ej. 7 tickets "manual de primeros
-- auxilios sin anillar" en la misma embarcacion). Desde la app nueva, la foto
-- se puede vincular a una observacion pendiente de una inspeccion anterior
-- (mismo tipo de inspeccion y embarcacion) y se suma como item al mismo ticket.
-- Columnas nuevas en registro_fotografico (nullable) + indice unico de items de
-- foto desde hoy (hay 1 duplicado historico, por eso el corte por fecha).
-- Ejecutar MANUALMENTE. Reejecutable: si.
-- La app nueva funciona sin este script (deja de mandar las columnas si no
-- existen), pero sin el no guarda el vinculo y no hay continuidad.
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA
-- Esperado: 0 filas (columnas nuevas aun no existen).
SELECT column_name FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'registro_fotografico'
  AND column_name IN ('foto_local_id', 'repite_ticket_id', 'repite_foto_id', 'vinculo_tipo');

-- Esperado (2026-11-29): 1 (duplicado historico; el indice nuevo no lo incluye).
SELECT count(*) AS referencias_duplicadas FROM (
  SELECT referencia_id FROM public.ticket_items
  WHERE origen_item = 'FOTO_OBSERVACION' AND referencia_id IS NOT NULL
  GROUP BY 1 HAVING count(*) > 1) x;

-- Esperado: 0 (ningun item de foto creado desde el corte).
SELECT count(*) FROM public.ticket_items
WHERE origen_item = 'FOTO_OBSERVACION' AND created_at >= '2026-11-30';

-- 1. CAMBIO
BEGIN;

ALTER TABLE public.registro_fotografico
  ADD COLUMN IF NOT EXISTS foto_local_id UUID,
  ADD COLUMN IF NOT EXISTS repite_ticket_id UUID
    REFERENCES public.tickets(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS repite_foto_id UUID,
  ADD COLUMN IF NOT EXISTS vinculo_tipo TEXT;

ALTER TABLE public.registro_fotografico
  DROP CONSTRAINT IF EXISTS registro_fotografico_vinculo_tipo_check;
ALTER TABLE public.registro_fotografico
  ADD CONSTRAINT registro_fotografico_vinculo_tipo_check
  CHECK (vinculo_tipo IS NULL
         OR vinculo_tipo = ANY (ARRAY['MANUAL'::text, 'SUGERENCIA'::text,
                                      'AUTOMATICO'::text, 'DESCARTADO'::text]));

COMMENT ON COLUMN public.registro_fotografico.foto_local_id IS
  'Id de la foto con observacion en el telefono (fotos_pendientes.item_id). Permite vincular offline.';
COMMENT ON COLUMN public.registro_fotografico.repite_ticket_id IS
  'Ticket de foto con observacion pendiente que esta foto repite (elegido de la lista o automatico).';
COMMENT ON COLUMN public.registro_fotografico.repite_foto_id IS
  'foto_local_id de una foto con observacion anterior (inspeccion propia aun sin ticket) que esta repite.';
COMMENT ON COLUMN public.registro_fotografico.vinculo_tipo IS
  'MANUAL, SUGERENCIA, AUTOMATICO o DESCARTADO (dijo que no es la misma). Igual que ast_hallazgos.';

-- Sin FK en repite_foto_id: apunta a un id del telefono que puede subir despues.
CREATE INDEX IF NOT EXISTS idx_registro_fotografico_foto_local
  ON public.registro_fotografico (foto_local_id)
  WHERE foto_local_id IS NOT NULL;

-- Una foto queda en un solo item de ticket (idempotencia del sync), desde hoy.
CREATE UNIQUE INDEX IF NOT EXISTS uq_ticket_items_foto_observacion
  ON public.ticket_items (referencia_id)
  WHERE origen_item = 'FOTO_OBSERVACION' AND referencia_id IS NOT NULL
    AND created_at >= '2026-11-30 00:00:00+00';

COMMIT;

-- 2. SOLO LECTURA: verificar
-- Esperado: 4 filas.
SELECT column_name, data_type FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'registro_fotografico'
  AND column_name IN ('foto_local_id', 'repite_ticket_id', 'repite_foto_id', 'vinculo_tipo');

-- Esperado: idx_registro_fotografico_foto_local y uq_ticket_items_foto_observacion.
SELECT indexname FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN ('idx_registro_fotografico_foto_local', 'uq_ticket_items_foto_observacion');
