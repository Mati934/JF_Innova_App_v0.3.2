# Tickets AST: un ticket por hallazgo real, vinculado por el auditor

> **Para qué es:** Decisión: cómo se sabe que un hallazgo AST repite uno anterior para que quede en un solo ticket.

- **Fecha:** 2026-11-29
- **Estado:** vigente
- **Fuente:** conversación con el usuario (pedido de que los hallazgos AST generen tickets como los NC de inspección).

## Qué se decidió

- Cada hallazgo AST finalizado genera un ticket (origen `AST`), salvo que **repita** un hallazgo pendiente:
  entonces se suma como ítem (ocurrencia) al ticket que ya existe, igual que los NC de inspección. Si ese
  ticket estaba cerrado, se reabre.
- El vínculo se resuelve en tres capas:
  1. **El auditor lo marca**: "Repetir hallazgo pendiente" o "¿Es un hallazgo pendiente? Vincular" en el AST
     (lista los hallazgos abiertos del mismo servicio; funciona offline). `vinculo_tipo = MANUAL`.
  2. **Sugerencia**: si escribe un título muy parecido (≥ 0,6) a uno pendiente sin vincularlo, la app muestra
     el anterior (título, detalle, foto) con el mensaje "Si es el mismo hallazgo, debes vincularlo".
     Vincular → `SUGERENCIA`; "No es el mismo" → `DESCARTADO` (no se vuelve a sugerir ni se vincula solo).
  3. **Respaldo automático en el sync**, por si se le olvida: título casi idéntico (≥ 0,85, al menos 2
     palabras útiles salvo que sea idéntico), mismo servicio y misma embarcación, contra tickets AST
     abiertos. `AUTOMATICO`, y queda en el historial del ticket.
- Solo AST desde 2026-08-31 (mismo corte que inspecciones) y en empresas con Tickets habilitado. Los
  hallazgos vacíos (sin título ni detalle) no generan ticket.
- Históricos: un script (`supabase_fix_tickets_ast_historicos_v1.sql`) crea los tickets de los AST desde el
  31-ago, agrupando solo lo obvio (título normalizado igual, o "pendiente informe N"). Ejecutado el 2026-11-29:
  60 tickets, 66 ítems, 6 repeticiones.

## Por qué

El hallazgo AST es texto libre: el mismo problema se escribe distinto cada día, así que no hay una clave fija
como la pregunta del checklist en inspecciones. Los auditores ya enlazaban a mano en el texto ("Hallazgo
pendiente informe 655"). Que lo decida la persona es lo que se usa en sistemas de seguridad; el texto solo
ayuda a recordarlo.

## Alternativas

- Un ticket por cada hallazgo sin agrupar (plan original): descartado, duplica tickets del mismo problema.
- Solo automático por texto: descartado como regla principal; con texto libre junta hallazgos distintos
  ("Gancho sin seguro" de dos grúas) y separa los mismos escritos distinto. Queda solo como respaldo con
  umbral alto.

## Consecuencias

- Columnas nuevas: `tickets.ast_informe_id`, `tickets.ast_hallazgo_id`, `ast_hallazgos.repite_hallazgo_id`,
  `ast_hallazgos.vinculo_tipo`, `ast_informes.tickets_generados_at`; ítem `AST_HALLAZGO`.
- Caché local `ast_hallazgos_abiertos` (SQLite v69) para vincular sin internet.
- Si el hallazgo vinculado todavía no tiene ticket (AST propio sin subir), el AST que lo repite espera hasta
  7 días; después se crea un ticket nuevo para no quedar trabado.
- Si un sync crea el ticket y falla su ítem, el siguiente lo repara (no se borra: `tickets` no tiene DELETE).
- Un falso positivo del automático se ve en el historial; hoy no hay botón para separar una ocurrencia de un
  ticket (pendiente si hace falta).
