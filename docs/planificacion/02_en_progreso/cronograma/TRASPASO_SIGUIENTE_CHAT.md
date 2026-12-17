# Traspaso: Programa de trabajo (ex Cronograma), siguiente etapa

> Para: la próxima sesión de Claude que siga con este módulo. Escrito el 2026-12-07 al cerrar una conversación larga.
> Léelo completo antes de tocar nada. Después lee, en este orden: `CLAUDE.md` (raíz), `docs/modulos/cronograma.md`,
> `PLAN.md`, `REQUISITOS.md` y `excel/ANALISIS_EXCEL.md` de esta carpeta.

> **Estado al cierre de la sesión siguiente (2026-12-07):** hecho el rediseño ([PLAN §0](PLAN.md)), la app ajustada
> (N1–N7), tests, revisión y docs. Mensaje para el tío en [MENSAJE_TIO_COLUMNAS_EXCEL.md](MENSAJE_TIO_COLUMNAS_EXCEL.md)
> (revisar con Mati). Migración v1 **aplicada** el 2026-12-07 (Mati la pegó en el SQL Editor; verificada). Lo que sigue de este archivo es el pedido original.

## 0. Qué te pide Mati (el usuario), en una frase

**Analiza a fondo los distintos programas de trabajo de los clientes y diseña algo que funcione para todos**, no solo
para el Excel PGR que ya se lee. Después:

1. Rehaz el modelo (rango de fechas, cambios durante el año, tipos de actividad que redirigen al módulo correcto).
2. Ajusta la app.
3. Aplica la migración. Mati autorizó ejecutar las migraciones que hagan falta; igual muestra el plan antes.
4. Escribe el mensaje para el tío (Jorge Fuenzalida, experto en prevención que elabora los programas). Debe decir
   qué columnas agregar a su Excel para que se suba directo a la app, con la lista de módulos y cierres genéricos
   que puede usar (§6).

Con buen criterio, no a ciegas: si algo de lo que pide Mati está mal o hay una forma mejor, díselo con evidencia
(regla de su `CLAUDE.md` global: objetividad, no complacencia). **No publicar nada** hasta que Mati lo diga
(memoria `cronograma-prototipo-no-publicar`).

## 1. Mensaje original de Mati (textual, 2026-12-07)

> ya, mira, se llama programa de trabajo, si la actividad esta atrasada, que aun se pueda nomas, pero que diga
> atrasada, lo que si, el programa que quede como libre de colocar el rango de fechas, pero que sea automatico, el
> inicio hoy y el fin en un año mas, automatico modificable, tambien el programa puede cambiar durante el año, que el
> admin pueda modificar algunas tareas, que tenga esa opcion de realizar tarea o un extra si es admin de modificar, o
> como lo tenias tu, modificar programa, en info o algo asi, tambien, el rango puede cambiar o algo asi, es que vi un
> cronograma que te voy a mandar que es de septiembre 2026 a septiembre 2027, tambien, los cronogramas son distintos
> segun la empresa, por ejemplo, ahora voy a mandar el cronograma de san agustin, osea, mas que mandar, es tener los
> archivos en la carpeta para que lo veas, ejecuta las migraciones que consideres que deban ser ejecutadas, mira la
> vaina de san agustin, en si me dijeron que cada una de las empresas a las que hay que hacerle cronogramas son
> distintas, pero es medio raro, asi que hay que hacer algo que funcione para todo, no se como hacerlo, pero si ves
> bien, en medida de control sale ya sea charla, capacitación, inspeccion, las charlas o capacitaciones se hacen en el
> registro de actividad, inspeccion depende si tenemos el checklist o cosas asi, analiza todo perfectamente, [...] si
> sale capacitacion redirige a registro de actividad con capacitacion, por lo mismo, analiza muy bien, [...] algo que
> se me habia ocurrido era que, mandes algo asi como, una columna extra que deberia tener cada fila o algo asi para
> que mi tio o quien haga ese programa ponga a que modulo deberia ir redirigido, y si no hay modulo tener un generico
> para cada caso, y para eso, hay que dar tambien el listado de modulos que tenemos, pero no me pases todos, pasame
> los que concuerden con el programa, [...] hacer el mensaje de que decirle a mi tio para que agregue a su excel de
> cronograma para que sea mas facil subirlo a la app de una, y con un listado de los modulos disponibles, y los
> genericos que tenemos

### Requisitos que salen de ese mensaje

| # | Requisito | Estado hoy |
|---|---|---|
| N1 | El nombre visible es **"Programa de trabajo"**, no "Cronograma" (tarjeta de Inicio, títulos, textos). La clave `CRONOGRAMA_EMPRESAS` no cambia. | La tarjeta dice "Cronograma"; la lista ya dice "Programas de trabajo". |
| N2 | Una actividad atrasada se puede seguir haciendo y se ve "Atrasada". | Ya funciona: verificar y mantener. |
| N3 | **Rango de fechas libre** por programa: inicio = hoy y fin = hoy + 1 año, propuestos automáticamente y editables. El rango se puede cambiar después. Ejemplo real: sept 2026 a sept 2027. | Hoy el programa es por **año calendario** (`anio`, meses 1–12). **Hay que rehacerlo.** |
| N4 | El programa cambia durante el período: el admin modifica actividades. En la ficha de una actividad: "Realizar" para todos y, si es admin, "Modificar". También "Modificar programa" (en Info o similar). | Existe editar actividad (lápiz en la ficha y menú del detalle) y "Editar datos". Revisar que se entienda y que cubra cambiar el rango. |
| N5 | Cada cliente tiene un formato distinto: algo que funcione para todos. | Solo se lee el formato PGR (matriz de meses). |
| N6 | Según el tipo de medida: **charla o capacitación** abre Registro de Actividad con ese tipo ya elegido; **inspección** abre su checklist si existe; si no hay módulo, un cierre **genérico** según el caso. | Hoy solo hay dos cierres: "MODULO" (abre la pantalla de inicio del módulo, sin parámetros) y "EVIDENCIA" (genérico). |
| N7 | Una **columna extra en el Excel** del tío donde indique a qué módulo va cada actividad, con una lista de valores permitidos (solo los módulos que aplican). | No existe. §6 trae un borrador. |
| N8 | Un **mensaje para el tío** que explique qué agregar a su Excel. | Borrador en §6; pulirlo con Mati. |

## 2. Estado actual (lo que ya existe)

- **Código** en `lib/features/cronograma/programas/`:
  - `data/lector_xlsx.dart`: lector propio de .xlsx. El paquete `excel` choca con `archive ^4`.
  - `data/lector_pgr.dart`: detecta la hoja PGR, la fila de meses y las filas Planificado/Realizado.
  - `data/programas_repository.dart`: Supabase, con borrado lógico.
  - `domain/programa.dart`: cálculo del cumplimiento.
  - `presentation/` (5 pantallas):
    - lista;
    - detalle con pestañas Mes, Año e Info;
    - ficha de actividad en hoja inferior;
    - formulario de actividad;
    - carga de Excel.
- La tarjeta `CRONOGRAMA_EMPRESAS` de `ModuleRegistry` abre `ProgramasScreen`.
- **Tests:** `test/cronograma_programas_test.dart` y `test/cronograma_lector_pgr_test.dart` (11, pasan); usan el Excel real.
- **Migración:** `supabase_migration_cronograma_programas_v1.sql`, **NO aplicada**. Las tablas nuevas no existen; verificado
  el 2026-12-07.
  - Como nunca se aplicó, **edita la v1 directamente** con el modelo nuevo. No hagas una v2.
  - Las 16 tablas `cronograma_*` viejas existen pero están vacías y sin uso. No colisionan con los nombres nuevos.
- **Revisión del 2026-12-07:** el agente `revisor-cambios` ya revisó el código. Se corrigieron:
  - cumplimientos paginados (Supabase corta en 1000);
  - filtros `inFilter` en lotes de 80;
  - `importarExcel` en orden seguro, con limpieza si falla;
  - UPDATE con `.select('id')` para detectar el bloqueo de RLS;
  - un año pasado vence también diciembre (`mesActual = 12`);
  - lector acotado a 2000 filas y 120 columnas, en `compute`, con XML dañado mapeado a un error claro.
- **Pendientes de esa revisión**, por decidir:
  - El cumplimiento de módulo es declarado ("¿Quedó registrada?") y no se vincula al registro real (`registro_id`).
  - La política de UPDATE de cumplimientos deja al autor cambiar cualquier columna.
  - El bucket `evidencias` es público (como en toda la app).
- **Empresas** (`empresa_modulos.habilitado`, 2026-12-07):
  - `CRONOGRAMA_EMPRESAS` está habilitado **solo para Servimaf**. JF Innova, que es quien lo usará, tiene la fila
    deshabilitada.
  - JF Innova tiene habilitados: `ACTIVIDADES_FORMATIVAS`, `AST`, `BUCEO_EQUIPAMIENTO`, `HISTORY`, `INSPECCION`,
    `RENDICIONES`, `TICKETS`, `VISITA_R003` y `VISITA_R004`.
- **Docs ya al día:** ficha `docs/modulos/cronograma.md`, `docs/base-de-datos/esquema-por-modulo.md`, `docs/glosario.md`,
  `docs/CHANGELOG.md`, y `README.md` y `PLAN.md` de esta carpeta.

## 3. Los archivos de clientes (carpeta `excel/`) y qué muestra cada uno

Analízalos tú también: los del tío son reales; el de transporte fue hecho con IA y es para sacar ideas.

### 3.1 `PGR CP Paredes 2026.xlsx` (formato matriz, el que ya se lee)

- Hojas "PGR 2026 2.0" y "pgr tipo".
- **Encabezado:** título, CÓDIGO, VERSIÓN, FECHA (serial de Excel) y "Elaborado por".
- **Columnas:** N°, ACTIVIDAD, RESPONSABLE, EXPUESTOS, EVIDENCIA y los meses ENE…DIC.
- **Por actividad hay dos filas:** "Planificado" y "Realizado". La celda del mes dice cuántas veces.
- **Período:** año calendario.
- Detalle en `excel/ANALISIS_EXCEL.md`.
- La columna EVIDENCIA dice cosas como "Registro de Actividad", "Informe" o "Registro". Hoy se propone `MODULO`
  (Registro de Actividad) solo cuando dice exactamente "Registro de Actividad".

### 3.2 `Programa de formación planta San Agustin 2026-2027.pdf` (otro cliente, otro formato)

Es un PDF de 5 páginas. La tabla de la página 5 es una imagen: renderízala con PyMuPDF (`fitz`) para leerla.
`pdftoppm` no está instalado.

- **Período:** septiembre 2026 a **octubre 2027**, más de 12 meses. Encabezado con CÓDIGO (vacío), FECHA "Sept-26" y
  VERSIÓN 0.1.
- **Una fila por actividad, con fecha exacta**, no una matriz de veces por mes. Columnas:
  - Mes;
  - Tema (Auto cuidado, IRL, Sierra de huincha, Despieladora, Grúas horquilla, Cinta de proceso, Selladora al vacío,
    Zunchadora, Plan de emergencia, Uso y manejo de extintores, Primeros auxilios, Riesgos eléctricos, Uso de EPP,
    Sustancias peligrosas, Orden y aseo…);
  - Línea (Formación transversal / Equipos críticos / Formación preventiva transversal / Refuerzo y actualización);
  - Dirigido a (Todo el personal / Operadores autorizados / Personal expuesto…);
  - Modalidad (Teórica / Teórico-práctica / Charla-refuerzo);
  - Duración (½ hora, 1 hora, 2 horas, 30 minutos, "A definir");
  - Responsable (APR / Jefatura, A coordinar);
  - **Fecha programada**;
  - **Fecha realizada**;
  - Evidencia ("Registro de asistencia + contenido impartido", "Registro + verificación práctica", "Registro +
    evidencia práctica", "Registro de actividad");
  - **Estado** (Realizado / Programado).
- Es un programa **solo de formación**: todo se cierra con Registro de Actividad, Capacitación o Charla.
- **Errores del propio documento**, que muestran que la importación debe validar y avisar:
  - "Febrero 2027" tiene fecha 18-02-**2026**.
  - "Abril 2027" tiene fecha 21-**05**-2027.
  - "Septiembre 2026 Sierra de huincha" figura realizada el 01-06-2026, antes de que empiece el programa.
  - En septiembre 2026 hay 3 actividades el mismo mes.
- Las páginas 1 a 4 dicen que la evidencia mínima es el registro de actividad con fecha, tema, duración, relator y
  participantes, que en equipos críticos hay verificación práctica, y que el cierre es "registro de actividad
  realizada". Encaja con el módulo Registro de Actividad (`ACTIVIDADES_FORMATIVAS`), que pide tipo, fecha y hora,
  asistentes, relator y fotos.

### 3.3 `Matriz IPER San Agustín Según DS 44.xlsm` (la fuente de los programas)

- Hoja "IPER", encabezado en la fila 17. Columnas: Área, Tarea, Peligros, Tipo de accidente, P, C, MR, Criticidad,
  **Medida de Control** (columna 20) y "Tipo Medida de Control" (vacía).
- Por el DS 44 (art. 8), el programa de trabajo se arma desde la IPER. El de transporte lo dice explícitamente.
- **Clave para el diseño:** una sola celda de "Medida de Control" junta **varias acciones de tipos distintos**.
  Valores reales, con su número de filas:
  - 14: "Charla correcto desplazamiento por lugares de trabajo / Inspección uso de calzado de seguridad / Inspección
    orden y aseo en lugares de trabajo".
  - 6: "Aplicar Protocolo MMC". También aparecen TMERT (3), RUV (1) y Psicosocial (1): protocolos del MINSAL.
  - 4: "Aplicar cualitativa y verificación de Exposición a frío".
  - 4: "Capacitación en Procedimiento de acción ante emergencias / Inspección señalización de vías de evacuación…".
  - 3: "Charla sobre riesgos eléctricos… / Inspección periódica de equipos y herramientas eléctricas / Inspección sobre
    señalización de riesgos eléctricos".
  - Otros: "Chequeo licencia de conducir / Inspección periódica vehículos / Capacitación en conducción a la defensiva",
    "Demarcar áreas de tránsito", "Instalación botonera pánico", "Personal apto físicamente", "Chequeo permanente del
    equipo / mantenciones preventivas".
- **Tipos de acción que aparecen:**
  - Charla.
  - Capacitación.
  - Inspección (EPP/calzado, orden y aseo, señalización, equipos eléctricos, vehículos, equipos).
  - Aplicar protocolo (MMC, TMERT, RUV, Psicosocial).
  - Chequeo o verificación (documentos, equipo).
  - Medidas de una sola vez (demarcar, instalar).
- **Implicancia:** cada acción debe ser una actividad separada en el programa, cada una con su tipo y su cierre. Al
  pasar de la IPER al programa, una medida con "Charla X + Inspección Y" se convierte en dos actividades.

### 3.4 `Programa_Trabajo_Preventivo_Transporte_2027_ES_IA_ES_PARA_SACAR_IDEAS.xlsx` (plantilla con IA, solo ideas)

- Hojas:
  - **Instrucciones:** trazabilidad con la IPER, jerarquía de controles del art. 9 y promoción obligatoria del art. 8
    (alcohol y drogas, vida saludable).
  - **Programa 2027:** una fila por medida. Columnas: ID P-001, Proceso, Puesto, Peligro, Riesgo, Nivel IPER, Medida,
    Jerarquía, Acción, Obligación del trabajador, Responsable de ejecución, Responsable de seguimiento, **Fecha inicio
    y Fecha término planificadas**, **Frecuencia** (Mensual, Trimestral, Semestral, Diaria/mensual, Por viaje,
    Según protocolo), Evidencia, **Indicador/meta**, Estado, % avance, Fecha real y Observaciones.
  - **Carta Gantt:** puntos por mes entre el inicio y el término.
  - **Seguimiento KPI:** cumplimiento = cumplidas / total, meta ≥ 90%, más pendientes, reprogramadas e inspecciones
    ejecutadas sobre programadas.
  - **Aprobación y difusión:** razón social, RUT, centro, representante legal, versión, fecha y medio de difusión.
- **Ideas útiles:**
  - Cada actividad con su **propia ventana** de inicio y término dentro del programa, más una **frecuencia**.
  - Estado "Reprogramada" con justificación.
  - Trazabilidad a la IPER: peligro y riesgo.
  - Responsable de seguimiento distinto del de ejecución.

## 4. Lo que hay que resolver (analízalo tú; abajo va mi propuesta para validar, no una orden)

### 4.1 Período del programa (N3)

- Hoy: `cronogramas.anio`, metas y cumplimientos por `mes` de 1 a 12. Eso no sirve para sept 2026 a oct 2027.
- **Propuesta:**
  - `cronogramas.fecha_inicio` y `cronogramas.fecha_fin`. Al crear: hoy y hoy + 1 año, editables. Se pueden cambiar
    después, con aviso si quedan metas o registros fuera del rango.
  - Metas y cumplimientos por **(anio, mes)** real. Por ejemplo, PK de metas `(tarea_id, anio, mes)`.
  - La UI recorre los meses del rango, no ENE…DIC.
  - "Mes en curso", "atrasada" y el % se calculan con fechas reales. Eso simplifica `mesActual`, que hoy vale -1 o 12.
- Al importar un PGR de año calendario, el rango es ese año.

### 4.2 Actividades con fecha exacta vs. veces por mes (N5)

- PGR: veces por mes. San Agustín: una fecha concreta, y a veces otra fecha de realizado. Transporte: ventana más
  frecuencia.
- **Propuesta:** un solo modelo con metas por mes (lo común a todos). Una actividad puede tener además
  `fecha_programada` (opcional, solo informativa o para avisos) y, en el futuro, una frecuencia como atajo para generar
  las metas.
- Un cumplimiento cuenta en el mes de su fecha. Hay que decidir qué pasa si se hace en otro mes: hoy se registra en el
  mes que el usuario elige en la ficha.

### 4.3 Tipo de actividad y a dónde redirige (N6, N7)

- **Propuesta.** Separar dos cosas que hoy están mezcladas en `tipo_cierre` + `modulo_key`:
  - **Tipo de actividad** (lo que es): `CHARLA`, `CAPACITACION`, `INSPECCION`, `PROTOCOLO`, `CHEQUEO`,
    `MEDIDA` (de una sola vez), `OTRO`.
  - **Destino del cierre** (dónde se registra): un módulo con **parámetros**. Por ejemplo,
    `{modulo: ACTIVIDADES_FORMATIVAS, tipo: CAPACITACION, tema: "…"}` o
    `{modulo: VISITA_R003, checklist: VISITA_R005}`, o bien un **genérico**.
- **Deep links que faltan en el código. Verifícalos, no confíes en esto:**
  - `FormativeActivityFormScreen({activityId})` no acepta tipo ni tema inicial. Habría que agregar `tipoInicial`
    (`CHARLA` / `CAPACITACION` / `SERVICIO` / `OTRO`, ver `formative_activity_form_screen.dart` líneas ~344 y ~689) y
    quizás tema y área prellenados. Eso calza con los campos `autocompletar` que ya existen en `cronograma_tareas`.
  - `GenericChecklistFormScreen(checklist: ConfigurableChecklist)` pide el objeto. Hay que cargarlo por
    `checklist_key` antes de abrir.
  - Registro de Visita R-003 (`VisitFormScreen`): el checklist anexo se elige dentro del formulario. Habría que poder
    pasarlo preseleccionado.
  - Para vincular el registro real al cumplimiento (`registro_id`), el módulo debería devolver el id al cerrar
    (`Navigator.pop(id)`), en vez de preguntar "¿Quedó registrada?".
- **Ojo con el offline:** esos módulos funcionan sin conexión y el programa no. Ver `PLAN.md` §6.
- **El módulo tiene que estar habilitado** para la empresa del usuario, JF Innova (§2). Si no, avisar o caer al genérico.

### 4.4 Importar "cualquier" formato (N5)

No intentes adivinar formatos arbitrarios: es frágil. **Propuesta en dos capas:**

1. **Plantilla canónica JF Innova**: la que el tío llenaría con las columnas de §6. Se lee directo y sin preguntas.
   Conviene que el PGR que ya usa el tío solo sume columnas, sin cambiar de forma.
2. **Mapeo de columnas** para el resto (San Agustín, otros clientes):
   - Se detecta la fila de encabezado.
   - El admin asigna cada columna a un campo: Actividad, Tipo, Módulo, Mes o Fecha, Veces, Responsable, Dirigido a,
     Evidencia.
   - Se guarda ese mapeo por cliente para la próxima vez.
   - Se mantiene el lector PGR actual como un caso conocido.

- **PDF** (San Agustín): no vale la pena leerlo automáticamente. Recomendación: pedir el Excel original o cargar a mano.
- **Validaciones con aviso** al importar:
  - fecha fuera del rango;
  - mes de la fila que no coincide con el de la fecha;
  - realizado antes del inicio;
  - módulo no habilitado;
  - tipo desconocido;
  - celdas con varias acciones (sugerir separarlas).
- Detectar el tipo por palabra clave cuando no hay columna ("Charla…" → `CHARLA`, "Capacitación…" → `CAPACITACION`,
  "Inspección…" → `INSPECCION`, "Aplicar Protocolo…" → `PROTOCOLO`), siempre como propuesta editable en la vista
  previa.

### 4.5 Modificar durante el período (N4)

- En la ficha: "Realizar" para todos y, si es admin, también "Modificar". Ya existe un lápiz.
- En Info: "Modificar programa" (datos, rango, actividades). Ya existe "Editar datos"; falta el rango.
- **Pregunta de negocio para Mati:** ¿se guarda historial de cambios del programa? (versión, quién y qué cambió). El
  DS 44 y la plantilla de transporte piden control de cambios. Recomendación: al menos `updated_at`, `updated_by` y
  una tabla `cronograma_cambios` simple.

### 4.6 Nombre (N1)

- "Programa de trabajo" en la tarjeta de Inicio (`ModuleRegistry`, `title`), los títulos, la ficha y el glosario.
- No cambies `modulo_key` ni los nombres de tablas.

## 5. Cómo trabajar (reglas del proyecto que aplican)

- Lee `.github/copilot-instructions.md`. Para SQL usa la skill `migracion-supabase`:
  - sección 0 de solo lectura;
  - `BEGIN…COMMIT` reejecutable;
  - verificación al final.
- **Mati autorizó ejecutar las migraciones necesarias** ("ejecuta las migraciones que consideres que deban ser
  ejecutadas"). Igual muéstrale qué cambia antes de ejecutar. MCP `supabase-write`; el anterior `apply_migration` fue
  rechazado por la capa de permisos: si pasa de nuevo, no reintentes igual, pídele que apruebe o que lo pegue en el
  SQL Editor.
- Habilitar `CRONOGRAMA_EMPRESAS` para JF Innova es un cambio de datos en producción: **pregunta antes**. Además
  expone el módulo a sus usuarios, lo que choca con "no publicar".
- Cambios de más de ~50 líneas en `lib/`: `flutter analyze`, tests dirigidos y luego el agente `revisor-cambios`.
- Al terminar, usa la skill `documentar-app` (ficha, esquema, glosario, CHANGELOG).
- Si dudas de una regla de negocio, pregúntale a Mati con `AskUserQuestion`; él decide. Hubo reunión con el tío el
  2026-12-08 (`PREGUNTAS_REUNION.md`): **pregúntale qué se habló** antes de cerrar el diseño.

## 6. Borrador: mensaje para el tío y lista de módulos

Pule este borrador con Mati. Va escrito para el tío: sin tecnicismos y corto. Muestra solo los módulos que calzan con
un programa de trabajo. Verifica cada uno en el código antes de enviarlo (`ModuleRegistry`, `docs/glosario.md`,
`docs/checklists/README.md`) y confirma que JF Innova los tenga habilitados.

---

**Asunto: Columnas para que el programa de trabajo se cargue directo en la app**

Hola Jorge: para que tu Excel del programa se suba a la app sin retoques, te pedimos agregar **dos columnas** a cada
actividad, al lado de EVIDENCIA. El resto queda igual.

1. **TIPO**: qué es la actividad. Usa una de estas palabras:
   `Charla` · `Capacitación` · `Inspección` · `Protocolo` · `Chequeo` · `Medida` (algo que se hace una vez: demarcar,
   instalar) · `Otro`.
2. **REGISTRO EN APP**: dónde se va a registrar. Usa uno de estos nombres:

| Escribe | Qué abre la app | Sirve para |
|---|---|---|
| `Registro de Actividad` | Registro de Actividad, con el tipo ya puesto (Charla o Capacitación según la columna TIPO) | Charlas, capacitaciones, inducciones, difusiones con asistentes |
| `Inspección Extintores` | Inspección de extintores | Revisión de extintores |
| `Visita R-003` | Registro de visita técnica (observaciones y fotos) | Inspecciones generales: orden y aseo, EPP, señalización, condiciones del lugar |
| `Visita R-003 / Eléctrico` | Visita con checklist de condiciones eléctricas (R-005) | Inspección de equipos e instalaciones eléctricas |
| `Visita R-003 / Pisos` | Visita con checklist de pisos y superficies (R-006) | Desplazamiento, caídas a mismo nivel |
| `Visita R-003 / Vehículos` | Visita con checklist de vehículos livianos (R-008) | Inspección periódica de vehículos |
| `Visita R-003 / Soldadora` | Visita con checklist de máquina soldadora (R-011) | Equipos de soldadura |
| `Checklist Herramientas` (indica cuál: manuales, taladro, esmeril, soldadora al arco, extensión) | Checklist de herramientas y equipos | Inspección de herramientas |
| `Checklist Equipo Crítico` (o `Paradas de emergencia de cintas`, `Transpaleta manual`) | Checklist de equipos críticos | Sierra, despieladora, cintas, selladora, zunchadora… |
| `AST` | Análisis Seguro de Trabajo | Trabajos que requieren AST |
| `Evidencia` | Foto o archivo + comentario | Todo lo que no tenga módulo: aplicar protocolos (MMC, TMERT, RUV, Psicosocial), chequeo de documentos, medidas de una vez, difusión de documentos |

- Si una medida junta varias cosas (por ejemplo, "Charla de desplazamiento + Inspección de orden y aseo"), sepárala en
  **una fila por cada cosa**: cada una se registra distinto.
- Si no sabes qué poner en REGISTRO EN APP, déjalo vacío: la app propone uno según el TIPO y lo podemos cambiar al
  cargar.
- El período del programa puede ser de cualquier fecha a cualquier fecha (por ejemplo, septiembre 2026 a septiembre
  2027). Indícalo en el encabezado con **FECHA INICIO** y **FECHA TÉRMINO**.

---

**Notas para ti (Claude), no para el tío:**

- **Antes de ofrecer cada opción, verifica que exista.**
  - Hoy "Checklist Herramientas" y "Checklist Equipo Crítico" son del **motor configurable** y están habilitados para
    otros clientes (M&S, MB Embajadores). Confirma cómo los abriría JF Innova (`checklist_navigation_nodes` /
    `empresa_checklists` o similar).
  - "Grúas horquilla" (`GRUA_HORQUILLA_PFA`) **solo existe dentro del módulo Hidroser**: no lo ofrezcas como opción
    general sin decidirlo con Mati. San Agustín tiene grúas horquilla.
  - `AST`, `INSPECCION` (buceo y embarcación) y `BUCEO_EQUIPAMIENTO` están habilitados para JF Innova. Los dos últimos
    no calzan con estos programas: no se ofrecen.
- **Genéricos:** hoy existe uno solo (`EVIDENCIA`: foto o archivo + comentario). Mati pidió "un genérico para cada
  caso".
  - Propón con criterio cuáles valen la pena, por ejemplo: "Inspección general" (¿basta con Visita R-003 sin anexo?),
    "Protocolo aplicado" (evidencia + documento) y "Difusión" (evidencia + n° de personas).
  - Advierte el costo: más genéricos significa más pantallas que mantener. Si un genérico solo cambia el texto del
    formulario, puede ser el mismo `EVIDENCIA` con distinta etiqueta según el TIPO.
- Mantén la compatibilidad: la columna EVIDENCIA vieja ("Registro de Actividad") debe seguir funcionando sin las
  columnas nuevas.
- **Valores en la base:** `tipo_actividad` y destino iguales en el check de Supabase, en el código y en
  `docs/glosario.md`.

## 7. Entregables esperados de la próxima sesión

1. Un análisis corto con la decisión de modelo (§4) y las preguntas que solo Mati puede contestar.
2. `supabase_migration_cronograma_programas_v1.sql` reescrita (rango de fechas, metas por año y mes, tipo y destino) y
   aplicada con su verificación.
3. La app ajustada:
   - nombre "Programa de trabajo";
   - rango editable;
   - meses del rango;
   - "Realizar" / "Modificar";
   - deep links con parámetros al menos a Registro de Actividad con el tipo;
   - importación con columnas TIPO y REGISTRO EN APP;
   - mapeo de columnas (o justificar por qué no todavía).
4. Tests actualizados, `revisor-cambios` y docs.
5. El mensaje final para el tío, en un `.md` aparte (`MENSAJE_TIO_COLUMNAS_EXCEL.md`), revisado con Mati.

## 8. Actualización final de Mati (2026-12-07, antes de irse)

Mati deja este archivo al chat nuevo y vuelve en ~10 minutos: **trabaja en autonomía** con lo que dice aquí. Pregunta
solo lo que de verdad no se pueda decidir solo, y deja esas preguntas juntas para cuando vuelva, sin bloquear el resto.

- **Servimaf** es la empresa propia de Mati: la usa como admin para ver todos los módulos. Que tenga el Cronograma
  habilitado no significa nada de negocio. El que lo usará es **JF Innova**.
- **Pregunta de Mati:** ¿es mejor que el módulo destino se abra solo desde la tarea (redirección), aunque la empresa no
  lo tenga habilitado, o habilitarle el módulo a la empresa?
  - **Recomendación (de la sesión anterior; valídala):** habilitar el módulo. `empresa_modulos` sigue siendo la única
    llave de acceso.
  - Abrir módulos no habilitados desde la tarea crearía una puerta trasera. Además, los registros quedarían en un
    módulo que la empresa no ve en Inicio ni en Historial, y no se podrían corregir ni revisar después.
  - En la práctica casi no cuesta nada: JF Innova ya tiene `ACTIVIDADES_FORMATIVAS` (charlas y capacitaciones),
    `VISITA_R003`, `VISITA_R004` y `AST`, que cubren casi todo.
  - **Cómo aplicarlo:** al crear o importar una actividad, ofrecer solo destinos habilitados para la empresa que
    ejecuta. Si el Excel pide uno no habilitado, avisar en la vista previa ("JF Innova no tiene X: se cerrará con
    Evidencia o pide habilitarlo") y caer al genérico.
  - Explícale esto a Mati en dos líneas cuando vuelva. Habilitar módulos es un cambio de datos en producción:
    **pregunta antes de hacerlo**.
- **Interfaz: simple, atractiva y fácil de entender.** Mati cree que la de ejecución ya está bien. La creación y
  edición de actividades (y el mapeo de columnas) queda a tu criterio. Prioriza:
  - pocas decisiones por pantalla y valores propuestos automáticamente (rango hoy → +1 año, tipo detectado del texto,
    destino según el tipo);
  - lo avanzado escondido (en "Más opciones").
  
  No sumes campos solo porque existen en algún Excel: los datos extra (peligro, riesgo, dirigido a, duración) pueden
  ir como texto opcional en la actividad.
