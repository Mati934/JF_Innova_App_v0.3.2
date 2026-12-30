# Requisitos: lavado de redes

> **Para qué es:** Lo que el cliente pidió, con su origen, separado de lo que suponemos nosotros.

## Dicho por el cliente

| # | Requisito | Origen |
|---|---|---|
| 1 | Automatizar la ficha que se envía al final de la jornada de lavado de redes. Hoy se manda su foto por WhatsApp. | Vicente, WhatsApp 2026-12-28 |
| 2 | La ficha informa los metros "y demás especificaciones". | Vicente, WhatsApp 2026-12-28 |
| 3 | Es **una ficha por lo que hacen en el día**. | Vicente, WhatsApp 2026-12-28 |
| 4 | El detalle va en Observaciones, donde "ponen bastantes mallas". | Vicente, WhatsApp 2026-12-28 |
| 5 | Partir con un plan piloto. | Vicente, WhatsApp 2026-12-28 |

## Se ve en la ficha

Número correlativo, operarios con RUT (hasta 7) y dos firmas: supervisor del servicio y supervisor del centro.
Detalle en [FICHA.md](FICHA.md).

## Confirmado con las fichas llenas (2026-12-28)

- Observaciones trae una lista de redes (jaula, código y a veces metros) más un total: conviene una fila por red.
- Los metros son **m²** en una ficha; la otra solo dice "metros".

## Suposiciones (confirmar, no construir sobre esto)

- "Automatizar" = llenarla en el celular y que salga un PDF, no que la máquina de lavado entregue los datos.
- Se llena en el centro. Hay internet, pero igual debe funcionar sin señal.
- No incluye boletas ni facturas (Mati preguntó por una boleta; Vicente describió una ficha de trabajo).

## Alcance propuesto para el piloto (borrador de Claude, sin aprobar)

- **Incluye:** llenar la ficha sin señal, detalle por filas con total de metros, operarios, dos firmas, PDF con
  número y compartirlo por WhatsApp.
- **Queda fuera:** facturación, conexión con la máquina de lavado, envío automático por WhatsApp, dashboard.
- Aunque el dashboard quede fuera, los datos se guardan estructurados (fila por malla), no como texto libre.
