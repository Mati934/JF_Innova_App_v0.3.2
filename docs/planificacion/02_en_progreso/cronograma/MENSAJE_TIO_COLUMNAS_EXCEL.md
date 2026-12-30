# Mensaje para Jorge: columnas del Excel del programa de trabajo

> **Para qué es:** Borrador del mensaje para Jorge Fuenzalida (elabora los programas de trabajo). Revisarlo con
> Mati antes de enviarlo. Escrito el 2026-12-07. Adjuntar `excel/EJEMPLO_PROGRAMA_TRABAJO.xlsx`.

---

**Asunto: Dos columnas para que el programa de trabajo se cargue directo en la app**

Hola Jorge:

Para que tu Excel del programa de trabajo se suba a la app sin retoques, te pedimos **agregar dos columnas** a cada
actividad, al lado de EVIDENCIA. Lo demás queda igual que siempre. Te adjunto un programa de ejemplo (de una empresa
ficticia) con las columnas ya puestas en amarillo, listas para elegir y una hoja "Cómo llenar".

**1. TIPO: qué es la actividad.** Escribe una de estas palabras:

- Charla
- Capacitación
- Inspección
- Protocolo
- Chequeo
- Medida (algo que se hace una vez: demarcar, instalar, señalizar)
- Otro

**2. REGISTRO EN APP: dónde se va a registrar en la app.** Escribe uno de estos nombres:

| Escribe | Qué abre la app | Sirve para |
|---|---|---|
| Registro de Actividad | El Registro de Actividad, con el tipo (Charla o Capacitación) y el tema ya puestos | Charlas, capacitaciones, inducciones y difusiones con asistentes |
| Registro de Visita | La visita técnica completa (observaciones y fotos) | Solo si quieres que la inspección quede como visita técnica con observaciones |
| Inspección Extintores | La inspección de extintores | Revisión de extintores |
| AST | El Análisis Seguro de Trabajo | Trabajos que requieren AST |
| Evidencia | Una foto o archivo y un comentario. En las inspecciones, además se marca que se hizo | Todo lo que no tenga formulario en la app: inspecciones generales (orden y aseo, EPP, señalización), aplicar protocolos (MMC, TMERT, Psicosocial…), chequear documentos, medidas de una vez |

**Tres cosas más:**

- **Varias acciones en una misma fila sí se pueden.** Si una medida junta varias cosas (como las medidas de
  control de la matriz IPER: "Charla de desplazamiento", "Inspección de calzado", "Inspección de orden y aseo"),
  escribe una por línea en la misma celda (Alt+Enter) y deja TIPO y REGISTRO EN APP en blanco. La app la carga
  como un grupo con una subtarea por acción, y cada una se registra por su lado. El ejemplo trae una fila así (la 14).
- **Si no sabes qué poner, déjalo en blanco.** La app propone el tipo y el registro según el nombre de la
  actividad, y lo revisamos al cargar.
- **El período puede ser cualquiera**, por ejemplo de septiembre 2026 a septiembre 2027. Escríbelo arriba, en el
  encabezado, con **FECHA INICIO** y **FECHA TÉRMINO**.

Si prefieres trabajar con una lista de una fila por actividad con su fecha (como el programa de San Agustín),
también sirve: con columnas para la actividad, la fecha programada, a quién va dirigida y, si puedes, TIPO y
REGISTRO EN APP. Solo te pedimos **el Excel y no el PDF**, porque el PDF no se puede cargar.

¿Nos puedes mandar el Excel del programa de San Agustín para probarlo?

Gracias.

---

## Notas para Mati (no enviar)

- **Solo van los registros que JF Innova tiene habilitados** (consulta del 2026-12-07 a `empresa_modulos`):
  Registro de Actividad, Registro de Visita (R-003), Inspección Extintores (R-004) y AST.
  - **Checklist Vehículos** existe en la app, pero JF Innova no lo tiene. Lo saqué del mensaje y de la plantilla.
    Si se lo habilitan, se vuelve a agregar. Si en el Excel viene igual, la app avisa y lo deja como Evidencia.
  - Los checklists de herramientas y de equipos críticos son del motor configurable y JF Innova no los tiene. Las
    grúas horquilla solo existen dentro de Hidroser. No se ofrecen.
- **Un solo cierre genérico (Evidencia)** en vez de uno por caso. Lo que cambia entre casos es el texto de ayuda,
  según el TIPO (lista de asistencia, checklist firmado, foto de la medida…). Así no hay más pantallas que mantener.
- La columna EVIDENCIA antigua sigue funcionando: si dice "Registro de Actividad", la app lo propone igual.
- La app también entiende "Visita R-003", "R-004", "extintores" o "Análisis Seguro de Trabajo"; la lista de arriba
  es la forma recomendada.
