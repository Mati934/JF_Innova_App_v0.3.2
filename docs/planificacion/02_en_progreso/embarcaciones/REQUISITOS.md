# Requisitos: embarcaciones

> **Para qué es:** Todo lo pedido sobre embarcaciones, con las palabras originales cuando las hay y de dónde sale.
> Fuente principal: [SEGUIMIENTO_REUNIONES.md](../../../1.%20Cosas/SEGUIMIENTO_REUNIONES.md) (revisado 2026-12-04).

## 1. Mati (2026-12-08)

- "Hay que hacer otro módulo específicamente para embarcaciones (el que ya está se va a eliminar, pero ahora no)."
- "Hay que hacer otro con otra pauta, o sea serán 2."
- "Pero antes hay que hacer algo de **pre zarpe**." → sin detalle todavía.

## 2. Correo del tío: listas de chequeo de embarcaciones para AquaChile

| Pedido | Estado | Cómo se entiende |
|---|---|---|
| Agregar **por separado** las listas de embarcaciones. | ⏳ faltan las listas | Cada lista es una inspección propia (no mezclada con buceo). Probablemente son "las dos pautas". |
| **Mantener el formato actual** del informe. | Regla | El PDF nuevo se parece al de embarcación de hoy (encabezado, dotación, fotos, firmas). |
| **Estado final nuevo**: Cumple conforme / Cumple con observaciones / No cumple. | ❌ | Conforme = sin observaciones o solo tolerables. Con observaciones = tolerables y/o moderadas y ≥ 80 %. No cumple = alguna intolerable o < 80 %. Falta ubicar "Importante" (ver PREGUNTAS #C2). |
| **Ponderación** distinta por criticidad. | ❌ | Hoy todas las preguntas valen lo mismo en el %. Pesos a definir por nosotros. |
| Escala **Tolerable / Moderado / Importante / Intolerable**. | ❌ | Decidido 2026-12-04: escala configurable por lista. Hay que emparejarla con la escala de tickets (Bajo/Medio/Alto/Intolerable) y el dashboard. |
| **Criticidad fija** por pregunta (el profesional no la cambia). | ❌ | Ya estaba en [CRITICIDAD_BACKLOG.md](../../03_por_realizar/CRITICIDAD_BACKLOG.md). En un módulo nuevo es más simple: nace fija. |
| **Comentario siempre disponible**. | ❓ | Observación en cualquier respuesta, no solo en "No cumple". |

## 3. Acuerdos del tío Jorge

| Pedido | Estado | Detalle |
|---|---|---|
| Embarcaciones: **pauta breve punto a punto**. | ⏳ esperando la pauta | ¿Es una de las dos pautas o el pre zarpe? (PREGUNTAS #A5). |
| Embarcaciones: **encabezado según resultado, sin "Suspendida"**. | ❌ | Hoy el informe y el correo usan `SUSPENDIDA` (`inspection_form_controller.dart`, `buildEmailTemplateValues`). En el módulo nuevo el encabezado muestra el estado final nuevo. |

## 4. Reunión 29-10-2026

- Dashboard: tarjeta de embarcación con columna "Embarcación" (✅ hecho, commit `a3f5198` del dashboard).
- Informes del dashboard: categoría "Embarcación (3.1, 3.2…)" después de Buceo. El módulo nuevo tiene que entrar ahí.
- Searov (⏸ stand by): "Embarcación" → "Embarcación de apoyo". No aplica al módulo nuevo salvo que se pida.

## 5. Reglas que vienen del sistema (no pedidas, pero obligatorias)

- Guardar **todos los datos posibles, estructurados**, para el dashboard (memoria `guardar-todos-los-datos`).
- Número de informe por empresa y tipo (`numeradores_informe`), asignado al finalizar; PDF solo con número real.
- Offline-first: se puede hacer sin señal (en el mar es lo normal) y sube al sincronizar.
- Hallazgos y tickets por "No cumple" con continuidad por embarcación + pregunta (hoy existe; ver ESTADO_ACTUAL §3).
- PDF con versión propia (`version-por-pdf`).
- Correo descartado hasta nuevo aviso (2026-11-08): no planificar envío por correo.
