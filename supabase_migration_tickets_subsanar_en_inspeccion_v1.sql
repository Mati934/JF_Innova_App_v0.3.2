-- =============================================================================
-- TICKETS: SUBSANAR DESDE LA INSPECCION  ·  2026-12-17
-- Si una pregunta con ticket abierto (NC por hallazgo) cumple en una nueva
-- inspeccion y el auditor adjunta foto, el sync subsana el ticket y lo deja en
-- revision. Este script guarda la decision en la respuesta y distingue
-- "subsanado en ticket" de "subsanado en inspeccion". Ejecutar MANUALMENTE.
-- Reejecutable: si (IF NOT EXISTS y checks reemplazados).
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA ------------------------------------------------------------
-- Esperado (2026-12-17): sin filas (las columnas aun no existen).
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'public'
  AND ((table_name = 'inspeccion_respuestas' AND column_name = 'subsana_ticket_id')
    OR (table_name = 'ticket_items' AND column_name IN ('subsanado_via','subsanado_inspeccion_id','subsanado_respuesta_id'))
    OR (table_name = 'ticket_item_subsanaciones' AND column_name IN ('via','inspeccion_id','inspeccion_respuesta_id')));

-- Esperado: check de acciones sin SUBSANADO_EN_INSPECCION.
SELECT pg_get_constraintdef(oid)
FROM pg_constraint
WHERE conname = 'ticket_historial_tomas_accion_check';

-- Esperado: 867 items, 248 subsanaciones (se marcaran 'TICKET' por defecto).
SELECT (SELECT count(*) FROM ticket_items) AS items,
       (SELECT count(*) FROM ticket_item_subsanaciones) AS subsanaciones;

-- 1. CAMBIO ------------------------------------------------------------------
BEGIN;

-- Decision del auditor: esta respuesta "Cumple" subsana este ticket.
ALTER TABLE public.inspeccion_respuestas
  ADD COLUMN IF NOT EXISTS subsana_ticket_id uuid
    REFERENCES public.tickets(id) ON DELETE SET NULL;

-- Como se subsano cada item.
ALTER TABLE public.ticket_items
  ADD COLUMN IF NOT EXISTS subsanado_via text NOT NULL DEFAULT 'TICKET',
  ADD COLUMN IF NOT EXISTS subsanado_inspeccion_id uuid
    REFERENCES public.actividades(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS subsanado_respuesta_id uuid
    REFERENCES public.inspeccion_respuestas(id) ON DELETE SET NULL;

ALTER TABLE public.ticket_items
  DROP CONSTRAINT IF EXISTS ticket_items_subsanado_via_check;
ALTER TABLE public.ticket_items
  ADD CONSTRAINT ticket_items_subsanado_via_check
    CHECK (subsanado_via IN ('TICKET', 'INSPECCION'));

-- Bitacora: lo mismo por cada subsanacion.
ALTER TABLE public.ticket_item_subsanaciones
  ADD COLUMN IF NOT EXISTS via text NOT NULL DEFAULT 'TICKET',
  ADD COLUMN IF NOT EXISTS inspeccion_id uuid
    REFERENCES public.actividades(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS inspeccion_respuesta_id uuid
    REFERENCES public.inspeccion_respuestas(id) ON DELETE SET NULL;

ALTER TABLE public.ticket_item_subsanaciones
  DROP CONSTRAINT IF EXISTS ticket_item_subsanaciones_via_check;
ALTER TABLE public.ticket_item_subsanaciones
  ADD CONSTRAINT ticket_item_subsanaciones_via_check
    CHECK (via IN ('TICKET', 'INSPECCION'));

-- Nueva accion del historial.
ALTER TABLE public.ticket_historial_tomas
  DROP CONSTRAINT IF EXISTS ticket_historial_tomas_accion_check;
ALTER TABLE public.ticket_historial_tomas
  ADD CONSTRAINT ticket_historial_tomas_accion_check
    CHECK (accion IN ('TOMADO', 'SOLTADO', 'FINALIZADO', 'REVISADO_APROBADO',
                      'REVISADO_RECHAZADO', 'REABIERTO', 'NUEVA_OCURRENCIA',
                      'SUBSANADO_EN_INSPECCION'));

CREATE INDEX IF NOT EXISTS idx_inspeccion_respuestas_subsana_ticket
  ON public.inspeccion_respuestas(subsana_ticket_id)
  WHERE subsana_ticket_id IS NOT NULL;

COMMIT;

-- 2. VERIFICAR ---------------------------------------------------------------
-- Esperado: 7 filas.
SELECT table_name, column_name, data_type, column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND ((table_name = 'inspeccion_respuestas' AND column_name = 'subsana_ticket_id')
    OR (table_name = 'ticket_items' AND column_name IN ('subsanado_via','subsanado_inspeccion_id','subsanado_respuesta_id'))
    OR (table_name = 'ticket_item_subsanaciones' AND column_name IN ('via','inspeccion_id','inspeccion_respuesta_id')))
ORDER BY 1, 2;

-- Esperado: incluye SUBSANADO_EN_INSPECCION.
SELECT pg_get_constraintdef(oid)
FROM pg_constraint
WHERE conname = 'ticket_historial_tomas_accion_check';

-- Esperado: todo 'TICKET' (867 / 248).
SELECT subsanado_via, count(*) FROM ticket_items GROUP BY 1;
SELECT via, count(*) FROM ticket_item_subsanaciones GROUP BY 1;
