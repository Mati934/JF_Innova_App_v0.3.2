# Pesos y resultado de las pautas de embarcación

> **Para qué es:** Cómo se calcula el % y el resultado (Cumple conforme / Cumple con observaciones / No cumple) de las
> pautas **Seguridad** y **Habitabilidad**, con ejemplos. **Aprobado por Mati el 2026-12-08** y en uso en la app
> (`lib/features/inspection/domain/resultado_pauta.dart`, probado en `test/pautas_embarcacion_test.dart`).

## 1. Criticidad fija

- Cada pregunta trae su criticidad desde la pauta (Excel del tío): **Tolerable, Moderado, Importante, Intolerable**.
- El auditor **no la puede cambiar**. Al marcar **No cumple**, la criticidad aparece debajo de la pregunta (solo
  lectura) para que sepa qué tan grave es. En Cumple / No aplica no se muestra.
- La observación se puede escribir en cualquier respuesta; en No cumple es obligatoria.

## 2. Peso de cada criticidad

| Criticidad | Peso |
|---|---:|
| Tolerable | 1 |
| Moderado | 2 |
| Importante | 3 |
| Intolerable | 4 |

**% de cumplimiento** = suma de pesos de las preguntas que **cumplen** ÷ suma de pesos de las preguntas que
**aplican** (Cumple + No cumple) × 100. Las **No aplica no cuentan** (ni arriba ni abajo).

Así, no cumplir una pregunta Importante baja el % tres veces más que una Tolerable.

¿Por qué 1-2-3-4? Es fácil de explicar y de revisar a mano. Con pesos más separados (1-2-4-8) los ejemplos de abajo
dan casi lo mismo, porque una Intolerable ya deja "No cumple" sola, sin importar el %.

La app ya calcula el % con pesos (`formulario_items.peso`, hoy casi todo en 1): solo hay que cargar el peso de cada
pregunta según su criticidad.

## 3. Resultado

Reglas del tío (correo de las listas de AquaChile):

| Resultado | Cuándo |
|---|---|
| **Cumple conforme** | Ningún No cumple, o solo No cumple **Tolerables**. |
| **Cumple con observaciones** | Hay No cumple Moderados (y/o Tolerables) **y** el % es **≥ 80 %**. |
| **No cumple** | Algún No cumple **Intolerable**, **o** el % es **< 80 %**. |

**Falta definir "Importante"** (el correo habla de 3 niveles y la pauta usa 4). Propuesta: **se trata como Moderado**
(deja "Con observaciones" si el % sigue ≥ 80 %), pero pesa más, así que pocas Importantes ya bajan del 80 %.
Alternativa más estricta: una Importante = "No cumple". Es decisión del tío.

Se revisa en este orden: 1) ¿hay Intolerable? → No cumple. 2) ¿% < 80? → No cumple. 3) ¿hay Moderado o Importante?
→ Con observaciones. 4) Si no → Cumple conforme.

## 4. Totales de cada pauta

| Pauta | Preguntas | Tolerable | Moderado | Importante | Intolerable | Peso total | Puede perder hasta (80 %) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Seguridad | 34 | 1 | 9 | 21 | 3 | 94 | 18,8 puntos |
| Habitabilidad | 24 | 4 | 15 | 5 | 0 | 49 | 9,8 puntos |

(Con todas las preguntas aplicando. Cada No aplica achica el total y el margen.)

## 5. Ejemplos

### Seguridad (peso total 94)

| Caso | No cumple | Puntos perdidos | % | Resultado |
|---|---|---:|---:|---|
| 1 | Ninguno | 0 | 100 % | Cumple conforme |
| 2 | 1 Tolerable (señalización de evacuación en camarotes) | 1 | 98,9 % | Cumple conforme |
| 3 | 3 Moderados | 6 | 93,6 % | Cumple con observaciones |
| 4 | 5 Importantes | 15 | 84,0 % | Cumple con observaciones (si Importante = Moderado) |
| 5 | 6 Importantes | 18 | 80,9 % | Cumple con observaciones, justo |
| 6 | 7 Importantes | 21 | 77,7 % | **No cumple** (bajo 80 %) |
| 7 | 4 Importantes + 4 Moderados | 20 | 78,7 % | **No cumple** (bajo 80 %) |
| 8 | Solo 1 Intolerable (sistema de achique) | 4 | 95,7 % | **No cumple** (hay Intolerable, aunque el % sea alto) |

### Habitabilidad (peso total 49, sin Intolerables)

| Caso | No cumple | Puntos perdidos | % | Resultado |
|---|---|---:|---:|---|
| 1 | 4 Tolerables (todas) | 4 | 91,8 % | Cumple conforme (solo Tolerables) |
| 2 | 2 Moderados | 4 | 91,8 % | Cumple con observaciones |
| 3 | 4 Moderados + 1 Tolerable | 9 | 81,6 % | Cumple con observaciones, justo |
| 4 | 5 Moderados | 10 | 79,6 % | **No cumple** (bajo 80 %) |
| 5 | 3 Importantes | 9 | 81,6 % | Cumple con observaciones |
| 6 | 2 Importantes + 2 Moderados | 10 | 79,6 % | **No cumple** |

En Habitabilidad **no hay Intolerables**: solo puede salir "No cumple" por el %. Con 5 Moderados ya no cumple.
¿Le parece bien al tío que sea tan sensible, o prefiere un umbral distinto por pauta?

### Con No aplica

Seguridad sin brazo hidráulico (3 preguntas N/A: 2 Importantes y 1 Moderado, 8 puntos): el total baja a 86 y el
margen a 17,2. 6 Importantes (18) → 79,1 % → **No cumple**, cuando con todo aplicando era "Con observaciones".
Es lo normal (se mide sobre lo que se revisó), pero conviene que el tío lo sepa.

## 6. Lo que se decidió (2026-12-08, Mati: "si funciona, está todo aprobado")

1. Pesos 1-2-3-4.
2. "Importante" se trata como Moderado: da "Con observaciones", no "No cumple" por sí sola.
3. 80 % para las dos pautas.
4. Tickets: Tolerable→Bajo, Moderado→Medio, Importante→Alto, Intolerable→Intolerable.
5. Si todo queda No aplica, no deja finalizar.

## 7. Estado en el sistema

- Hecho (2026-12-08): "Importante" en el enum `nivel_criticidad`; 58 preguntas cargadas con criticidad y peso
  (`supabase_migration_pautas_embarcacion_v1.sql`); criticidad fija con candado en la app; cálculo del resultado;
  PDF v0.2.3 con "RESULTADO" (sin "Suspendida"), mismo formato que embarcación.
- Pendiente: dashboard (resultado nuevo, orden y colores de "Importante", emparejamiento con tickets).
