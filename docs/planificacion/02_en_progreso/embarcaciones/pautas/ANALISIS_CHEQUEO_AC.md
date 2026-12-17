# Análisis: Chequeo de embarcaciones AC nuevo formato.xlsx

> **Para qué es:** Qué trae el Excel del tío (2026-12-08) y cómo se carga. Se usan solo las hojas **"Lista de chequeo"**.

## Hojas

| Hoja | Qué es | Se usa |
|---|---|---|
| Hoja1 | Borrador por columnas (Documentales, Habitabilidad, Seguridad, Brazo hidráulico, Sala de máquinas), sin criticidad. | No: es el origen de las otras dos. |
| Lista de chequeo de Seguridad | 34 preguntas, columnas Área · N° · Ítem · Criticidad. | **Sí → pauta Seguridad** |
| Lista de chequeo Habitabilidad | 24 preguntas, mismas columnas. | **Sí → pauta Habitabilidad** |

## Seguridad (34)

| Área (categoría) | Preguntas | Criticidades |
|---|---:|---|
| Adm | 2 | 1 Importante, 1 Moderado |
| Cocina-Comedor | 7 | 5 Importante, 1 Moderado, 1 Tolerable |
| Puente | 4 | 1 Intolerable, 3 Importante |
| Camarotes | 2 | 2 Importante |
| Cubierta | 6 | 1 Importante, 5 Moderado |
| Sala de máquinas | 10 | 2 Intolerable, 7 Importante, 1 Moderado |
| Brazo hidráulico | 3 | 2 Importante, 1 Moderado |

Intolerables: 10 (sistemas de navegación y comunicación), 27 (partes móviles protegidas), 29 (sistema de achique).

## Habitabilidad (24)

| Área (categoría) | Preguntas | Criticidades |
|---|---:|---|
| Administrativo | 10 | 3 Importante, 6 Moderado, 1 Tolerable |
| Cocina - Comedor | 8 | 2 Importante, 4 Moderado, 2 Tolerable |
| Servicios higiénicos | 2 | 1 Moderado, 1 Tolerable |
| Camarotes | 4 | 4 Moderado |

Sin Intolerables.

## Cosas a revisar con el tío

1. **Preguntas repetidas entre pautas**: "permiso de embarco vigente" está en las dos (Importante en ambas).
   Si se hacen las dos el mismo día, se responde dos veces. ¿Está bien?
2. **Repetida dentro de Seguridad**: 22 "sensor de humo operativo en sector de sala de máquinas" y 28 "sensores de humo
   operativas en sala de máquinas" dicen lo mismo. ¿Se quita una?
3. **Ubicación rara**: en Seguridad, "Dispositivos pirotécnicos" y "chalecos salvavidas" están en Cocina-Comedor.
   ¿Es la categoría correcta o va en Cubierta/Puente?
4. Pregunta 30 "Se visualizan movimientos del eje durante faenas de buceo": está escrita al revés (si "cumple",
   ¿se ven movimientos?). Propuesta: "No se visualizan movimientos del eje durante faenas de buceo".
5. Nombres de categorías: "Adm" → "Administrativo" (como en Habitabilidad).
6. Faltas de ortografía a corregir al cargar: "pereceibles", "operativas" (sensores/sistemas), espacios dobles.

## Cómo se carga (propuesta)

- Cada hoja es una **pauta** de `INSPECCION_EMBARCACION` (Seguridad, Habitabilidad; la actual queda como "Original").
- Área → categoría; N° → orden; Criticidad → criticidad fija + peso ([PESOS_Y_RESULTADO.md](../PESOS_Y_RESULTADO.md)).
- Antes: agregar "Importante" al enum `nivel_criticidad` en Supabase.
