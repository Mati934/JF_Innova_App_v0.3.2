-- =============================================================================
-- TURNO v4: fechas libres (sin tope de 14 dias)  ·  2026-11-29
-- Desde 2026-11-29 la app deja elegir cualquier fecha de ingreso y una salida
-- estimada de cualquier largo (solo no antes del ingreso). El check
-- turnos_egreso_estimado_chk exigia egreso_estimado <= ingreso_fecha + 13 y
-- rechazaria el sync de un turno largo. Se reemplaza por egreso >= ingreso.
-- Ejecutar MANUALMENTE. Reejecutable: si (DROP IF EXISTS + ADD).
-- Pasos: 0 (solo lectura) -> 1 (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA
-- Esperado: turnos_egreso_estimado_chk =
--   CHECK (((egreso_estimado >= ingreso_fecha) AND (egreso_estimado <= (ingreso_fecha + 13))))
SELECT conname, pg_get_constraintdef(oid)
FROM pg_constraint
WHERE conrelid = 'public.turnos'::regclass AND contype = 'c'
ORDER BY conname;

-- Esperado: 0 (ninguna fila viola la regla nueva).
SELECT count(*) AS filas_invalidas
FROM public.turnos
WHERE egreso_estimado < ingreso_fecha;

-- 1. CAMBIO
BEGIN;

ALTER TABLE public.turnos
  DROP CONSTRAINT IF EXISTS turnos_egreso_estimado_chk;

ALTER TABLE public.turnos
  ADD CONSTRAINT turnos_egreso_estimado_chk
  CHECK (egreso_estimado >= ingreso_fecha);

COMMIT;

-- 2. SOLO LECTURA: verificar
-- Esperado: turnos_egreso_estimado_chk = CHECK ((egreso_estimado >= ingreso_fecha))
SELECT conname, pg_get_constraintdef(oid)
FROM pg_constraint
WHERE conrelid = 'public.turnos'::regclass
  AND conname = 'turnos_egreso_estimado_chk';
