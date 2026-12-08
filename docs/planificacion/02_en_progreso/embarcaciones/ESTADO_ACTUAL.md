# Estado actual: inspección de embarcación (2026-12-08)

> **Para qué es:** Qué hace hoy la inspección de embarcación, para saber qué copiar, qué conservar y qué no
> repetir en el módulo nuevo. Ficha completa: [inspeccion-buceo-embarcacion.md](../../../modulos/inspeccion-buceo-embarcacion.md).

## 1. Dónde vive

- Módulo `INSPECCION` ("Nueva Inspección – Barcos / Buceo"), compartido con buceo. Empresas: AquaChile, JF Innova, Servimaf.
- `tipo_actividad = INSPECCION_EMBARCACION` en `actividades`. Preguntas en `formulario_items` (54, **sin empresa**: se
  comparten por tipo). Uso real: casi todo AquaChile (72 de 82 actividades al 2026-11-08).
- Código: `lib/features/inspection/` (setup, form controller de ~2.000+ líneas, `pdf_generator_service.dart`,
  `deferred_pdf_service.dart`). Variante Searov aparte (`INSPECCION_EMBARCACION_SEAROV`, 75 preguntas, en stand by).

## 2. Qué captura

| Dato | Dónde |
|---|---|
| Área, centro, puerto abierto/cerrado, contratista, embarcación | `actividades` (`embarcacion_id`, `contratista_id`, `centro_id`) |
| N° de zarpe, hora inicio/término, correo empresa, observaciones de cierre | `verificaciones_embarcacion` (solo esas columnas) |
| Dotación: patrón, maquinista, tripulantes | `actividad_participantes` |
| Respuestas Cumple / No cumple / No aplica, observación, criticidad elegida a mano | `inspeccion_respuestas` |
| Fotos (con observación, vínculo a observaciones pendientes) | `registro_fotografico` |

## 3. Qué hace después

- **Número de informe** por empresa y tipo, al pasar a `En Seguimiento` (trigger). PDF solo con número.
- **Hallazgos y tickets** automáticos por NC, solo si la actividad tiene `embarcacion_id`. Continuidad:
  empresa + tipo + `item_id` + embarcación + hallazgo abierto (la misma NC en la misma embarcación reutiliza el ticket).
- **Fotos con observación** vinculables a observaciones abiertas anteriores de la misma embarcación (2026-11-29).
- **Dashboard**: tarjeta de embarcación, tickets tipo `EMBARCACION` (naranja), informes semanal/mensual.

## 4. Pre zarpe: qué hay

**Nada como módulo o checklist.** Lo único relacionado:

- Campo **"Número de Zarpe"** en el encabezado de la inspección de embarcación (`numero_zarpe`, desde DB v17), sale en el PDF como "N° ZARPE".
- En la pauta Searov, la pregunta "La embarcación cuenta con autorización de Zarpe al día (personal a bordo debe coincidir con zarpe)".
- En buceo, la verificación crítica "autorización autoridad marítima".

## 5. Problemas conocidos que el módulo nuevo no debe repetir

| Problema | Detalle |
|---|---|
| Criticidad elegida a mano | Los auditores la bajan (en buceo, 73 % de los NC). El dashboard muestra la fija y el PDF la elegida: no coinciden. |
| Escala de 3 niveles fija en código | Las listas nuevas usan 4. |
| % sin ponderar | Todas las preguntas valen lo mismo. |
| Estado "SUSPENDIDA" | Pedido sacarlo del encabezado de embarcación. |
| Preguntas sin empresa | Si otro cliente usa el tipo, hereda las preguntas de AquaChile. |
| Orden de categorías fijo para buceo | `categoryOrder` en el PDF; embarcación sale desordenada. |
| Diseño del PDF por texto `tipoFaena` | Entre 2026-03-31 y 2026-10-28 el PDF diferido salió con diseño de buceo y sin dotación. |
| Embarcación de otro servicio no aparece | Hay que reasignarla en Administración, no crearla de nuevo. |

## 6. Qué conservar al eliminar el módulo viejo (más adelante)

- Los informes, tickets y hallazgos históricos (Historial, dashboard). Eliminar = sacar la tarjeta / el tipo de la
  pantalla de inicio, **no** borrar datos.
- Decidir si los hallazgos abiertos del módulo viejo siguen en el nuevo (misma embarcación, ¿misma pregunta?): las preguntas serán otras, así que la continuidad por `item_id` se corta.
- El dashboard tiene que sumar viejo + nuevo en la tarjeta de embarcación durante la transición.
