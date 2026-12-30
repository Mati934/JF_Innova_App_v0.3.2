# Fotos con observación: continuidad entre inspecciones

> **Para qué es:** Decisión: cómo evitar varios tickets por la misma observación con foto repetida en inspecciones seguidas.

- **Fecha:** 2026-11-29
- **Estado:** vigente
- **Fuente:** pedido del usuario tras [tickets AST](tickets-ast-vinculo-hallazgo.md).

## Qué se decidió

- Las fotos con observación siguen agrupándose por observación escrita dentro de la inspección, pero si la
  observación **repite** una pendiente se suma como ítem al ticket existente (reabre si estaba cerrado).
- Contexto: misma empresa, mismo tipo de inspección (buceo o embarcación) y misma embarcación. Sin embarcación
  no se generan tickets de fotos y la inspección queda pendiente hasta tenerla (igual que los NC; antes se
  creaban tickets de fotos sin embarcación y se perdía la marca para reprocesar los NC).
- Un vínculo manual solo se respeta si el ticket es de la misma empresa, tipo y embarcación.
- Mismas tres capas que AST: el auditor vincula (`MANUAL`), sugerencia por texto parecido (`SUGERENCIA`), "No es
  la misma" (`DESCARTADO`) y respaldo automático en el sync con texto casi idéntico (`AUTOMATICO`).
- La foto guarda en `registro_fotografico` su id del teléfono (`foto_local_id`) y el vínculo
  (`repite_ticket_id` si eligió un ticket abierto, `repite_foto_id` si eligió una foto de una inspección propia
  aún sin ticket).
- El sync genera los tickets de inspecciones en orden de fecha, para que la de ayer tenga ticket antes que la de
  hoy.

## Por qué

En los datos había la misma observación con varios tickets en la misma embarcación (7 de "manual de primeros
auxilios sin anillar" en JULIETA V entre el 6 y el 21 de noviembre) y auditores que escribían "(pdte 31 10
2026)" a mano. La observación es texto libre, así que se usa el mismo criterio que en AST.

## Alternativas

- Agrupar solo por texto exacto entre inspecciones: descartado como regla única (falla con textos reescritos);
  queda como parte del respaldo automático.
- Fusionar los tickets duplicados históricos: no se hizo (algunos ya están tomados o subsanados); pendiente de
  decidir.

## Consecuencias

- `registro_fotografico` solo lo lee el dueño de la inspección (RLS): el vínculo con una foto anterior solo se
  resuelve con fotos propias; con tickets abiertos de otros auditores se vincula por el ticket.
- Al sumar una ocurrencia, el ticket pasa a apuntar a la última inspección (PDF y N° de informe de la última).
- Sin la migración aplicada la app sigue subiendo las fotos (deja de mandar las columnas nuevas), pero no guarda
  el vínculo. `supabase_migration_tickets_fotos_observacion_v1.sql` se ejecutó el 2026-11-29: el índice único
  de ítems de foto rige desde el 2026-11-30 (deja fuera 1 referencia duplicada histórica).
