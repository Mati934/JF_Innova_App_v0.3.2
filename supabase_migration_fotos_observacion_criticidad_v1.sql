-- =============================================================================
-- FOTOS CON OBSERVACION: criticidad v1 · 2026-12-15
-- El auditor elige la criticidad de cada foto con observacion (buceo y
-- embarcacion) y descuenta del % de cumplimiento: Tolerable 0,5 · Moderado 1 ·
-- Importante 1,5 · Intolerable 2 puntos; tope 10; no baja de 80 si las
-- preguntas daban >= 80. Detalle: docs/decisiones/fotos-observacion-cumplimiento.md
-- Columna nueva en registro_fotografico (nullable: las fotos anteriores y las
-- que no son "con observacion" quedan NULL = no descuentan).
-- Ejecutar MANUALMENTE. Reejecutable: si.
-- La app nueva funciona sin este script (deja de mandar la columna si no
-- existe), pero sin el la criticidad queda solo en el telefono y en el PDF.
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA
-- Esperado: 0 filas (la columna aun no existe).
SELECT column_name FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'registro_fotografico'
  AND column_name = 'criticidad';

-- 1. CAMBIO
BEGIN;

ALTER TABLE public.registro_fotografico
  ADD COLUMN IF NOT EXISTS criticidad TEXT;

ALTER TABLE public.registro_fotografico
  DROP CONSTRAINT IF EXISTS registro_fotografico_criticidad_chk;
ALTER TABLE public.registro_fotografico
  ADD CONSTRAINT registro_fotografico_criticidad_chk CHECK (
    criticidad IS NULL
    OR criticidad IN ('Tolerable', 'Moderado', 'Importante', 'Intolerable')
  );

COMMENT ON COLUMN public.registro_fotografico.criticidad IS
  'Criticidad de la foto con observacion (elige el auditor). Descuenta del % de cumplimiento: Tolerable 0.5, Moderado 1, Importante 1.5, Intolerable 2 puntos; tope 10; no baja de 80 si las preguntas daban >= 80. NULL = no descuenta.';

COMMIT;

-- 2. VERIFICAR
-- Esperado: 1 fila, text.
SELECT column_name, data_type FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'registro_fotografico'
  AND column_name = 'criticidad';
