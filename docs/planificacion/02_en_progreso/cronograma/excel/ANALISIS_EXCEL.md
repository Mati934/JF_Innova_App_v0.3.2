# Análisis del Excel "PGR CP Paredes 2026.xlsx"

> **Para qué es:** Qué trae el Excel de programa de trabajo que usa el tío, cómo se lee, qué problemas tiene y
> qué significa para la carga en la app. Revisado el 2026-12-07.

## 1. Qué es

**PGR = Programa de Gestión de Riesgos** de un cliente ("CP Paredes"), año 2026. Lo elabora Jorge Fuenzalida
(Experto en Prevención de Riesgos). Es el "programa" que el tío ofrece como servicio a las empresas: una lista de
actividades preventivas con los meses en que toca cada una, y lo realizado mes a mes.

## 2. Hojas

| Hoja | Qué tiene | ¿Sirve para cargar? |
|---|---|---|
| Listado de medidas de control | 32 medidas de control (charlas, capacitaciones, protocolos, inspecciones). Parece salir de la matriz de riesgos del cliente. | No directamente: es un catálogo. |
| Control de Cambios | Versión 0.1, "Se genera el documento", 2024-01-01. | No (dato del documento). |
| **PGR 2026 2.0** | El programa 2026 (código PGR-001, versión 0.4). **A medio hacer** (ver §4). | Sí, una vez corregido. |
| **pgr tipo** | El mismo programa, versión 2024 (0.3). **Completo**: 34 actividades con nombre. | Sí: es el mejor ejemplo del formato. |

## 3. Cómo está armada la hoja PGR

- **Encabezado**: título "PROGRAMA DE GESTIÓN DE RIESGOS 2026", fecha, código (`PGR-001`) y versión.
- **Columnas**: N° · Actividad · Responsable · Expuestos · Evidencia · Cumplim. · ENE … DIC · Cumplimiento mensual.
- **Dos filas por actividad**:
  - `Planificado`: un 1 en los meses en que toca (en este Excel **siempre es 1**; nunca 2 o más).
  - `Realizado`: un 1 en los meses en que se hizo.
- **Cumplimiento por actividad** = Σ realizado ÷ Σ planificado (fórmula en la columna S).
- **Cumplimiento general** = promedio de los cumplimientos por actividad.
- Pie: "Elaborado por" y "Revisado y Aprobado por", con firma.

Ejemplo (actividad 1, "Inducción al hombre nuevo"): planificada los 12 meses, realizada enero a abril → 4/12 = 33%.

### Valores que aparecen

- **Responsable**: casi siempre "Experto en Prevención de Riesgos" (un **cargo**, no una persona); una vez "Conductores".
- **Expuestos**: Todo el personal, Conductores, Operarios, Personal Administrativo, Conductor Grúa Horquilla.
- **Evidencia** (cómo se demuestra que se hizo):

| Evidencia en el Excel | Veces | Cierre propuesto en la app |
|---|---|---|
| Registro de Actividad | 15 | **Módulo Registro de Actividad** (`ACTIVIDADES_FORMATIVAS`: charlas y capacitaciones con relator, asistentes y HH). Calza por nombre y por contenido. |
| Informe de Inspección | 11 | Módulo de inspección o checklist si existe uno que calce; si no, subir archivo. |
| Listas de chequeo | 2 | Checklist del motor configurable (si se crea) o subir archivo. |
| Registro de inspección | 1 | Igual que Informe de Inspección. |
| Obligación de Informar | 2 | Subir archivo (registro firmado). |
| Procedimiento Actualizado | 1 | Subir archivo. |
| Informe Cualitativo Mutual | 1 | Subir archivo. |
| Acta de Protocolo | 1 | Subir archivo. |
| Protocolo RUV | 1 | Subir archivo. |

## 4. Problemas encontrados

1. **"PGR 2026 2.0" está a medio hacer**: las actividades 2 a 19 apuntan con fórmulas a "Listado de medidas de
   control", pero saltándose una fila de por medio (D4, D6, D8…), así que se usa solo la mitad del listado. Las
   17 actividades (N° 20 a 37; no hay 24) **no tienen nombre**. Además, los responsables, expuestos y evidencias quedaron los de la
   versión 2024: ej. "Examen ocupacional conductor" con evidencia "Registro de inspección".
2. **El cumplimiento general está mal calculado**: promedia solo `S7:S28` (las primeras 11 actividades) y no las 34.
3. **Promedio vs. total**: el general promedia porcentajes. Eso da el mismo peso a una actividad de 1 vez al año
   que a una de 12 veces. La otra forma es Σ realizado ÷ Σ planificado del programa. Hay que elegir una (pregunta
   para el tío).
4. La numeración salta (no hay 11, 12 ni 24).
5. Nombres hechos con fórmulas que apuntan a otra hoja: varias librerías no las calculan al leer el Excel. La
   plantilla de carga debe tener **texto**, no fórmulas.

## 5. Qué significa para la app

- **El formato de carga es el mismo del tío**, no uno inventado: la app busca la fila con "ACTIVIDAD" y los meses
  ENE…DIC, y lee las filas `Planificado` (y opcionalmente `Realizado`). Así el tío sigue usando su planilla.
- Requisitos de la planilla para cargarla: nombres como texto (sin fórmulas), una actividad por par de filas y una
  columna opcional **Módulo** si se quiere fijar el cierre. Si no viene, se propone según la Evidencia (tabla §3) y
  el admin lo confirma en la vista previa.
- Datos del programa que se guardan: código, versión, fecha, elaborado por, cliente y año.
- Datos de cada tarea que se guardan: N°, actividad, responsable (texto, es un cargo), expuestos, evidencia
  esperada y meta por mes.
- **Fila Realizado**: si un programa se carga a mitad de año, puede traer meses ya hechos. Se pueden cargar como
  cumplimientos "importados" (sin evidencia adjunta) o ignorarse (pregunta para el tío).
- "X veces al mes" sigue soportado (celda con 2, 3…), aunque este Excel solo use 1.
