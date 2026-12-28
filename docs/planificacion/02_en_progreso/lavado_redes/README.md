# Lavado de redes (Planilla de Trabajo Diario)

> **Para qué es:** Carpeta única del posible módulo de lavado de redes: contexto, lo pedido, la ficha en papel,
> el flujo y lo que falta preguntar.

Estado (2026-12-28): **levantando requisitos**. Nada programado, sin plazo ni precio comprometidos.
Ya llegaron dos fichas llenas. Próximo paso: las respuestas de [PREGUNTAS.md](PREGUNTAS.md), parte A.

## Contexto

- Contacto: Vicente, del servicio Manaris (Chiloé). Llegó por el tío de Mati.
- Quiere un **plan piloto** para dejar de llenar a mano la ficha diaria del lavado de redes.
- Hoy la ficha se llena en papel y se manda una foto por WhatsApp al final de la jornada.
- La ficha está impresa a nombre de **Sociedad Comercial ACMV SpA** (Chacao Viejo, Ancud), no de
  Manaris. Falta saber qué relación tienen.

## Archivos

| Archivo | Qué tiene |
|---|---|
| [REQUISITOS.md](REQUISITOS.md) | Lo pedido, con su origen, y lo que solo suponemos. |
| [FICHA.md](FICHA.md) | Los campos de la ficha en papel, uno por uno, y sus dudas. |
| [FLUJO.md](FLUJO.md) | Cómo trabajan hoy y borrador de cómo sería con la app. |
| [PREGUNTAS.md](PREGUNTAS.md) | Lo que falta saber, por prioridad. |
| [ficha/](ficha/) | Fotos de fichas. Las llenas se llaman `privada_*` y **no se suben** (repo público; traen RUT y firmas): están solo en el PC de Mati. |

## Evaluación técnica preliminar

- **No cabe en el motor de checklists** tal como está: solo acepta respuestas Sí/No/No aplica, sin números ni filas
  repetidas ([límites](../../../modulos/checklists-configurables.md#límites-actuales-requieren-código)). La ficha
  tiene operarios, horas, dos firmas y un detalle de redes con metros. Va como **módulo normal**.
- Patrón más parecido para el detalle: [Registro de inmersiones](../../../modulos/registro-inmersiones.md) (encabezado,
  varias personas, varias filas por persona, borrador sin señal, PDF y número por empresa). No tiene firmas; para eso,
  el patrón de Registro de Visita.
- Confirmado con las dos fichas llenas (2026-12-28). Falta la parte A de las preguntas antes de diseñar tablas.

## Decisiones tomadas

| Fecha | Decisión | Origen |
|---|---|---|
| 2026-12-28 | Crear esta carpeta para reunir requisitos, ficha y flujo. | Mati |
