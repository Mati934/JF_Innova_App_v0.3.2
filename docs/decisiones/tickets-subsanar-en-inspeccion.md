# Los tickets de NC se pueden subsanar desde una nueva inspección

- **Fecha:** 2026-12-17
- **Estado:** vigente
- **Fuente:** conversación con Mati (idea de su tía), 2026-12-17

## Qué se decidió
- Si una pregunta tiene un ticket abierto (NC por pregunta, misma empresa, tipo de inspección y embarcación), la
  tarjeta de la pregunta lo muestra. Si en la nueva inspección **cumple** y el auditor agrega **foto**, el ticket se
  subsana con esa inspección al sincronizar.
- La foto **no es obligatoria** para responder, pero sin foto el ticket no se subsana.
- El ticket **no se cierra solo**: queda en revisión (`FINALIZADO_PENDIENTE_REVISION`) y el admin aprueba o rechaza.
- Se guarda **cómo** se subsanó (`subsanado_via`: `TICKET` o `INSPECCION`) para distinguirlo en la app y el dashboard.
- Sin internet: el sync baja antes los tickets abiertos a una caché local.
- Alcance inicial: solo NC por pregunta de buceo y embarcación.

## Por qué
Verificar en terreno que algo ya cumple es una evidencia más fuerte que una foto subida después, y es como se
cierran los hallazgos en una auditoría (verificación de eficacia). Mantener la revisión del admin conserva el control
que ya existe.

## Alternativas
- Cerrar el ticket directo al cumplir: descartado por Mati; se mantiene la revisión.
- Exigir foto para responder Cumple: descartado; la foto solo se pide para subsanar.
- Ventana de confirmación en cada pregunta: descartado; el aviso va dentro de la tarjeta para no interrumpir.

## Consecuencias
- Columnas nuevas en `inspeccion_respuestas`, `ticket_items` y `ticket_item_subsanaciones`, y una acción nueva del
  historial (`supabase_migration_tickets_subsanar_en_inspeccion_v1.sql`). Base local v73.
- Un "Cumple" marcado con poco cuidado podría subsanar un ticket: lo frenan la foto y la revisión del admin.
- Fotos con observación y AST no se subsanan así (pendiente si se pide).
