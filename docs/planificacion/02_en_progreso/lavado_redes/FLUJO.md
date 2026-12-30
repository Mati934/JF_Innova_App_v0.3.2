# Flujo: lavado de redes

> **Para qué es:** Cómo trabajan hoy y cómo sería con la app. Lo marcado con (?) no está confirmado.

## Hoy

1. Cada operario tiene su talonario y su lugar de trabajo.
2. Lavan redes peceras o loberas de una o más jaulas, con disco o con lanza.
3. El operario llena una ficha por día, detalla las redes en Observaciones y la firma. También firma el centro.
4. Manda la foto a un grupo de WhatsApp donde están la encargada de la empresa mandante, el jefe de servicio
   (Vicente), el operario y el centro de cultivo.

## Con la app

Idea de Mati (2026-12-28): **no calcar la ficha**, sino estandarizar el flujo. La persona registra su trabajo y la
ficha se arma sola. Maqueta: [maqueta/lavado-de-redes.html](maqueta/lavado-de-redes.html).

1. **Iniciar jornada.** Centro y operarios. Fecha y hora de ingreso se ponen solas.
2. **Agregar red**, a medida que lavan o todas al final: tipo, jaula, método y profundidad. La app sugiere el código y
   calcula los m².
3. **Terminar jornada.** Resumen con total y subtotal por método, hora de salida automática y dos firmas.
4. **Compartir.** PDF con número, al mismo grupo de WhatsApp, y queda en el Historial.

## Cálculo de m²

| Red | Fórmula | A 10 m | Comprobado con |
|---|---|---|---|
| Pecera | 40 m de ancho × 4 paredes × profundidad | 1600 m² | Ficha 003630: 2 mallas = 3200 |
| Lobera | ancho × 1 pared × profundidad | 400 m² si el ancho es 40 | Ficha 003070: 4 redes = 1600 |

El ancho de la lobera es editable: Vicente dice que es variable. Se guardan ancho, paredes, profundidad y resultado.

## Código de la red

Cada red tiene su código y cambia con el cambio de redes, cada 6 meses. La app recuerda el último código por jaula y
tipo de red, y se corrige cuando cambia. Cada ficha guarda el código que tenía ese día.
