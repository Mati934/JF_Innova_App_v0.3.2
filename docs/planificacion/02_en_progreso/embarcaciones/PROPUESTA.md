# Propuesta (borrador para discutir)

> **Para qué es:** Cómo armar el módulo nuevo de embarcaciones y el pre zarpe. No es plan aprobado: se ajusta con
> las respuestas de [PREGUNTAS.md](PREGUNTAS.md) y cuando lleguen las pautas.

> **Actualizado 2026-12-08:** Mati decidió **un solo módulo**: el actual (`INSPECCION`). Las secciones de abajo
> sobre "módulo nuevo" y tablas propias quedan como histórico. Lo vigente es §0.

## 0. Cómo se hace (vigente)

- **Pre zarpe**: hecho (tipo de informe, `es_pre_zarpe`, `area_id`, PDF v0.2.2, historial local).
- **Pautas Seguridad y Habitabilidad** como "formatos" de `INSPECCION_EMBARCACION`, igual que Searov:
  `formato_informe` = `SEGURIDAD` / `HABITABILIDAD` y preguntas en `formulario_items` con
  `tipo_actividad = INSPECCION_EMBARCACION_SEGURIDAD` / `_HABITABILIDAD` (`FormatoInspeccion.bancoPreguntas`).
  Ventaja: tickets, Historial y dashboard las cuentan como embarcación sin cambios. Hay que ampliar el check
  `actividades_formato_informe_check`. En la pantalla salen como tres tipos ("Embarcación · Original / Seguridad /
  Habitabilidad").
  - **Numeración**: con este camino comparten el correlativo de embarcación. Si el tío quiere numeración propia por
    pauta, hay que usar `tipo_actividad` nuevos (más trabajo en tickets y dashboard). **Pregunta abierta.**
- Criticidad fija, pesos y resultado: [PESOS_Y_RESULTADO.md](PESOS_Y_RESULTADO.md).

## 1. ¿Módulo nuevo o motor de checklists?

El motor de checklists configurables **no alcanza** hoy: no aplica criticidad ni reglas, no tiene selector de embarcación
ni dotación, no genera hallazgos/tickets y su PDF es genérico. Lo pedido (criticidad fija de 4 niveles, ponderación,
estado final con umbral 80 %, tickets por embarcación, formato del informe actual) pide **módulo propio** (skill
`nuevo-modulo`). Coincide con lo que dice Mati.

## 2. ¿Dos módulos o uno con dos pautas?

Mati dice "serán 2". Recomendación: **un solo módulo con las pautas como datos**, que se puede mostrar como dos tarjetas
si se quiere.

| | Un módulo, N pautas (recomendado) | Dos módulos separados |
|---|---|---|
| Código | Una pantalla, un PDF, un sync | Todo duplicado |
| Tercera pauta mañana | Se carga como datos (SQL), sin publicar app | Otro módulo más |
| En Inicio | Una tarjeta con selector de pauta, o dos tarjetas que abren la misma pantalla | Dos tarjetas |
| Dashboard | Una tabla, filtro por pauta | Dos fuentes |

Lo que de verdad cambia entre pautas (preguntas, criticidad, pesos, quizás encabezado) cabe en datos. Si una de las
dos pautas resulta muy distinta (otro tipo de respuestas, otra lógica), se reevalúa.

## 3. Pre zarpe

Sin información todavía. Dos formas posibles según lo que sea:

- **A. Paso previo dentro del módulo**: antes de la inspección se completa un chequeo corto de pre zarpe de esa embarcación
  (documentos, dotación coincide con el zarpe, elementos de seguridad, clima). Queda ligado a la misma embarcación y fecha.
- **B. Registro propio**: una tarjeta aparte, rápida, que se hace cada vez que la embarcación sale, sin informe largo.
  Si es así y es solo Sí/No/NA sin tickets, **podría ir al motor de checklists** sin programar.

Hay que saber quién lo llena (¿el auditor o el patrón?), cada cuánto y si bloquea algo (PREGUNTAS §A).

## 4. Datos (idea inicial, a confirmar)

Tablas nuevas y propias (no reutilizar `formulario_items` sin empresa):

- `emb_pautas` + `emb_pauta_versiones` (preguntas congeladas por versión, con categoría, criticidad fija y peso;
  por empresa). Escala de criticidad configurable por pauta (decisión 2026-12-04).
- `emb_inspecciones` (cabecera: empresa, pauta y versión, centro, contratista, embarcación, zarpe, horas, estado final,
  % ponderado, número de informe) y `emb_respuestas`, `emb_dotacion`, `emb_fotos`.
- Pre zarpe: `emb_prezarpe` (o versión del motor), ligado a embarcación y fecha.
- Hallazgos/tickets: reutilizar las tablas de tickets existentes con `tipo_inspeccion` nuevo, para que el dashboard los siga contando.

Alternativa más barata: seguir guardando en `actividades` con un `tipo_actividad` nuevo (ej. `INSPECCION_EMBARCACION_V2`)
para heredar Historial, numeración, tickets y dashboard sin tocarlos. Menos limpio, mucho menos trabajo. **Decidir con
cuánta urgencia se necesita.**

## 5. Orden sugerido

1. Recibir y analizar las pautas y la definición de pre zarpe (dejarlas en [pautas/](pautas/)).
2. Cerrar las preguntas de criticidad, pesos y estado final.
3. Pre zarpe (más chico, va primero).
4. Módulo nuevo con la primera pauta → PDF → tickets → dashboard.
5. Segunda pauta (debería ser solo datos).
6. Más adelante: sacar el tipo embarcación del módulo viejo de la pantalla de inicio.
