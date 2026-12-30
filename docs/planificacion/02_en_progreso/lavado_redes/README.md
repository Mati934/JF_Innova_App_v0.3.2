# Lavado de redes (Planilla de Trabajo Diario)

> **Para qué es:** Carpeta única del posible módulo de lavado de redes: contexto, lo pedido, la ficha en papel,
> el flujo y lo que falta preguntar.

Estado (2026-12-30): **módulo programado**, habilitado solo en Servimaf. Falta probarlo en teléfono (Mati y su tío) antes de
responderle a Vicente. Qué hace hoy: [ficha del módulo](../../../modulos/lavado-redes.md). Sin plazo ni precio comprometidos.

## Contexto

- Contacto: Vicente, del servicio Manaris (Chiloé). Llegó por el tío de Mati.
- Quiere un **plan piloto** para dejar de llenar a mano la ficha diaria del lavado de redes.
- Hoy la ficha se llena en papel y se manda una foto por WhatsApp al final de la jornada.
- La ficha está impresa a nombre de **Sociedad Comercial ACMV SpA** (Chacao Viejo, Ancud), no de
  Manaris. Falta saber qué relación tienen.

## Archivos

| Archivo | Qué tiene |
|---|---|
| [PLAN.md](PLAN.md) | **El módulo en la app**: pantalla, reglas, datos, Historial y qué falta decidir. |
| [REQUISITOS.md](REQUISITOS.md) | Lo pedido, con su origen, y lo que solo suponemos. |
| [FICHA.md](FICHA.md) | Los campos de la ficha en papel, uno por uno, y sus dudas. |
| [FLUJO.md](FLUJO.md) | Cómo trabajan hoy y borrador de cómo sería con la app. |
| [PREGUNTAS.md](PREGUNTAS.md) | Lo que falta saber, por prioridad. |
| [maqueta/](maqueta/lavado-de-redes.html) | Ejemplo navegable del flujo. No es la app: no guarda nada. |
| [ficha/](ficha/) | Fotos de fichas. Las llenas se llaman `privada_*` y **no se suben** (repo público; traen RUT y firmas): están solo en el PC de Mati. |

## Evaluación técnica preliminar

- **No cabe en el motor de checklists** tal como está: solo acepta respuestas Sí/No/No aplica, sin números ni filas
  repetidas ([límites](../../../modulos/checklists-configurables.md#límites-actuales-requieren-código)). La ficha
  tiene operarios, horas, dos firmas y un detalle de redes con metros. Va como **módulo normal**.
- Patrón más parecido para el detalle: [Registro de inmersiones](../../../modulos/registro-inmersiones.md) (encabezado,
  varias personas, varias filas por persona, borrador sin señal, PDF y número por empresa). No tiene firmas; para eso,
  el patrón de Registro de Visita.
- Confirmado con las dos fichas llenas (2026-12-28). Tablas propuestas en el plan.

## Decisiones tomadas

| Fecha | Decisión | Origen |
|---|---|---|
| 2026-12-28 | Crear esta carpeta para reunir requisitos, ficha y flujo. | Mati |
| 2026-12-28 | No calcar la ficha: estandarizar el flujo y que la ficha se arme sola. | Mati |
| 2026-12-30 | Se descarta la maqueta como piloto: se hace como módulo de la app, en un solo formulario y sin "Iniciar jornada". | Mati |
| 2026-12-30 | Plan aprobado. Red nueva igual a la anterior (solo jaula y código); ingreso = hora de abrir el módulo, con un selector más simple; tarjeta nueva en el Historial; PDF de una hoja con las firmas al pie y "Generado por Servimaf". | Mati |
| 2026-12-30 | Cuenta compartida para el piloto. Empresa y usuario se crean al final; primero se prueba en Servimaf. Corregir fichas finalizadas queda fuera. | Mati |
