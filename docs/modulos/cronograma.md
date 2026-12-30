# Programa de trabajo (ex Cronograma)

> **Para qué es:** Ficha del módulo Programa de trabajo: qué hace hoy, reglas de negocio, tablas, pantallas y pendientes.

> Claves: `CRONOGRAMA_EMPRESAS` (programas de trabajo; tarjeta "Programa de trabajo"), `CRONOGRAMA_PLANTILLAS` (admin del sistema viejo; tarjeta escondida desde 2026-12-17)
> Estado: **visible también en el APK release** desde 2026-12-09 (decisión de Mati; migraciones v1, v2 y v3 aplicadas) · Última revisión: 2026-12-28
> Empresas con el módulo (2026-12-07, `empresa_modulos.habilitado`): solo **Servimaf**. Aquachile, Hidroser, JF Innova, Laboratorio CIBA, M&S y Vaxxinnova tienen la fila pero deshabilitada. Decisión: lo usará JF Innova (falta habilitarlo).
> Plan: carpeta [cronograma/](../planificacion/02_en_progreso/cronograma/README.md) (`PLAN.md`, 2026-12-07).

## Qué hace

Programas de trabajo (el PGR, Programa de Gestión de Riesgos, u otro formato) **de un cliente** (ej. "Empresa Benji"),
que ve y ejecuta la empresa del sistema que tiene el módulo (JF Innova). Cada programa cubre un **período libre**
(por defecto hoy → un año) y tiene actividades con **X veces por mes**; el % de cumplimiento se ve por cliente y
por mes. Cada actividad tiene un **tipo** (charla, capacitación, inspección…) y un **lugar donde se registra**
(un módulo de la app o una evidencia). Las actividades se cargan desde el Excel del cliente o a mano.

## Reglas de negocio

- **Solo con internet** (como Tickets). Sin conexión muestra un bloqueo con "Reintentar".
- **Quién hace qué**: los admin del módulo (`cronograma_es_admin()`: admin de una empresa con el módulo habilitado,
  o superadmin; en la app `UserSession.esAdmin`) crean, modifican, cargan el Excel y eliminan. El admin de otra
  empresa sin el módulo (ej. Aquachile) no ve ni edita programas; cualquiera que vea el programa **realiza** actividades. Un registro lo anula su autor o un admin; un
  no admin solo puede anular a su nombre y con motivo (trigger `cronograma_cumplimiento_solo_anular`), y solo
  registra en actividades del programa, en meses del período y con fecha de hoy.
- **Visibilidad** (`visibilidad`): `TODAS` = todas las empresas con `CRONOGRAMA_EMPRESAS` habilitado;
  `RESTRINGIDA` = solo empresas o personas en `cronograma_accesos` (la pantalla para elegirlas está pendiente).
- **Cliente**: texto libre; si coincide con una empresa del sistema se vincula (`cliente_empresa_id`). No se
  permite otro programa del mismo cliente con período que se cruce.
- **Período**: `fecha_inicio`–`fecha_fin`. Propuesta automática: 12 meses completos desde el primer día del mes
  actual (ej. 1 dic 2026 – 30 nov 2027; decisión de Mati, 2026-12-07). Editable al crear y después ("Modificar programa"). Máximo 24 meses (check
  `cronogramas_periodo_chk`). Si el período nuevo deja metas o registros fuera, la app avisa antes de guardar
  (no se borran: quedan guardados y vuelven a verse si el período se amplía).
- **Tipo de actividad** (`tipo_actividad`): Charla, Capacitación, Inspección, Protocolo, Chequeo, Medida, Otro.
  Se propone solo según el nombre ("Charla…", "Inspección…") y se puede cambiar.
- **Dónde se registra** (`tipo_cierre` + `modulo_key`): Registro de Actividad (`ACTIVIDADES_FORMATIVAS`),
  Registro de Visita (`VISITA_R003`), Inspección Extintores (`VISITA_R004`), Checklist Vehículos
  (`VISITA_ACTIVIDADES_VEHICULOS`), AST (`AST`) o **Evidencia** (cierre genérico). Se propone según el tipo:
  charla/capacitación → Registro de Actividad; inspección → el módulo que calce por nombre (extintores,
  vehículos) o, si no hay módulo, **Evidencia con check** (decisión de Mati, 2026-12-07; Registro de Visita se
  puede elegir a mano); lo demás → Evidencia. Al crear o modificar solo se ofrecen los módulos
  habilitados para la empresa (`empresa_modulos` local, igual que Inicio).
- **Grupos y subtareas** (`es_grupo`, `tarea_padre_id`; migración v2): un grupo junta varias acciones
  bajo un mismo tema (ej. una medida de control de la matriz IPER con charla + dos inspecciones). Cada **subtarea**
  tiene su tipo, su registro, sus meses y sus cumplimientos; el **grupo** no tiene metas ni se realiza (la base
  rechaza cumplimientos de un grupo, y una subtarea solo puede colgar de un grupo del mismo programa). Un solo nivel. El % y los conteos cuentan subtareas y actividades sueltas,
  nunca grupos. Eliminar un grupo elimina sus subtareas. El admin crea un grupo ("Agregar grupo"), le agrega
  subtareas desde su ficha y puede mover una actividad a un grupo (Más opciones → Grupo).
- **Realizar**:
  - Registro de Actividad: abre el formulario con el **tipo y el tema ya puestos**; al finalizarlo la actividad
    queda cumplida y **vinculada al registro** (`registro_id`, un registro no puede cumplir dos veces). Si el
    vínculo falla se ofrece "Reintentar".
  - Otros módulos: abre el módulo y al volver pregunta si quedó registrada (declarado, sin vínculo).
  - Evidencia: foto/archivo y/o comentario (al menos uno); el texto de ayuda cambia según el tipo (lista de
    asistencia, checklist, foto de la medida…). En una **inspección** se exige marcar "Se realizó: <actividad>" y
    adjuntar foto o archivo (el comentario queda opcional). Una actividad de módulo también se puede cerrar con evidencia.
  - Si el módulo de destino no está habilitado para la empresa, se cierra con evidencia y se explica por qué.
  - Un borrador del Registro de Actividad finalizado después desde Inicio **no** queda vinculado (pendiente).
- **Frecuencia** (`frecuencia`, migración v3, aplicada): Diaria, Semanal, Quincenal, Mensual, Bimestral,
  Trimestral, Cuatrimestral, Semestral, Anual o Una vez; vacía = meses elegidos a mano. Genera las metas desde el mes de
  la fecha programada (o el primero del período): Semanal 4 al mes, Quincenal 2, Mensual 1, Bimestral…Anual 1 cada
  2…12 meses, Una vez 1, Diaria 1. En el formulario es "¿Cada cuánto se hace?"; cambiar un mes a mano la deja en
  "Elegir meses"; cambiar la fecha regenera los meses. La app envía `frecuencia` solo si se usa.
- **Cómo se cuenta cada frecuencia** (2026-12-11, decisión de Mati; [decisión](../decisiones/programa-diaria-por-dia.md)):
  - **Diaria**: se sigue **por día**. En el mes en curso la tarjeta muestra "Hoy 0/1" ("Hecha hoy", "Pendiente hoy" u
    "Hoy no corresponde") y "14 de 22 días"; al día siguiente vuelve a pendientes. En el % pesa como **1 meta al
    mes**, cumplida en proporción: días distintos con registro ÷ días que corresponden (ej. 14/22 = 0,64). Así lo
    diario no se come el % (Σ realizado ÷ Σ planificado). Lo importado del Excel cubre el mes (el Excel marca por mes).
  - **Días que corresponden** (`dias_semana`, migración v4, aplicada 2026-12-11): se eligen en cada actividad
    diaria: Lunes a viernes (por defecto, NULL), Lunes a sábado o Todos los días. Un registro en un día que no
    corresponde igual suma. Feriados no se descuentan. Se cuentan los días del mes calendario completo.
  - **Semanal / Quincenal**: 1 registro por **tramo** del mes: semanas 1–7, 8–14, 15–21 y 22 a fin de mes;
    quincenas 1–15 y 16 a fin. Dos registros en la misma semana no cubren otra. Tramos fijos de al menos 7 días
    para que una actividad de cada lunes (o viernes) caiga siempre en los 4 (con semanas de calendario un mes
    tendría 4 o 5 y no calzaría con las 4 metas). En el mes en curso se ve "Pendiente esta semana · 2 de 4 semanas".
  - **Mensual y las demás**: cuentan registros, como antes; cumplida queda así hasta fin de mes.
  - El aviso "N actividades pendientes este mes" de la lista cuenta actividades que no completan el mes.
- **Excel** (detalle en [PLAN.md](../planificacion/02_en_progreso/cronograma/PLAN.md)): se aceptan dos formatos.
  - **Matriz** (PGR): una fila por actividad y columnas ENE…DIC con P/R. Cada mes acepta un número o una marca
    ("X" = 1, "XX" = 2, "✓"). Cada mes se ubica en su primera
    aparición dentro del período (avisa si un mes queda sin lugar).
  - **Filas**: una fila por actividad con FECHA PROGRAMADA (o MES); la fecha queda en la actividad.
  - **Varias acciones en una celda** se cargan como **grupo con una subtarea por acción**: una por línea
    (Alt+Enter, como las medidas de control de la IPER) o separadas por " / ", " + " o " ; " cuando lo que sigue
    empieza con una acción reconocida ("Charla…", "Inspección…"); así "calzado de seguridad / calzado adecuado" no
    se corta. Las subtareas heredan meses, responsable, dirigido a y evidencia de la fila; el tipo y el registro
    se proponen por acción (o se toman de TIPO / REGISTRO EN APP si traen un valor por acción). El grupo se nombra
    con la columna PELIGRO o RIESGO si viene; si no, "primera acción (+N acciones)". En la vista previa cada fila
    se puede "Cargar como una sola actividad". Lo "Realizado" de la fila se copia a cada subtarea.
  - Columna opcional **FRECUENCIA** (sinónimos: "Cada 3 meses", "1 vez al año", "Permanente" = Diaria, PERIODICIDAD):
    en FILAS el mes de inicio es la FECHA PROGRAMADA o el MES (si no, el primero del período) y las metas se generan
    en todo el período, aunque dure más de 12 meses; una fila FILAS puede traer solo FRECUENCIA. En MATRIZ, si la
    fila marcó meses, mandan los meses y no se guarda la frecuencia. Con frecuencia, la columna VECES no se usa
    (Semanal = 4, etc.). Lo realizado que cae en un mes sin meta suma su meta. Solo se reconoce el encabezado
    FRECUENCIA (o FRECUENCIA DE LA ACTIVIDAD, PERIODICIDAD), no "frecuencia de exposición". Frecuencia desconocida = aviso.
  - **Matriz IPER** (2026-12-09): si la tabla tiene la columna **MEDIDA DE CONTROL**, esa es la actividad (la
    columna TAREA de la IPER es el trabajo, no la actividad). Se lee ÁREA (en celdas combinadas, la de arriba), el
    puesto (columna sin título al lado del área) como dirigido a y PELIGROS como detalle; el grupo de una fila se
    nombra "Área · Peligro". No necesita fechas: el período es el del programa. FRECUENCIA y REGISTRO EN APP van con
    **una línea por medida**, en el mismo orden (una sola línea vale para todas); **sin FRECUENCIA queda Mensual**
    (con aviso). Así basta con agregarle esas 2 columnas a la IPER del cliente.
  - **Formas de cargar** (cuando una fila junta medidas o hay medidas repetidas entre filas, y ninguna fila trae
    fecha, MES ni meses marcados): la vista previa ofrece 3 y recomienda una.
    - *Una actividad por medida*: cada medida distinta una sola vez (se juntan sus áreas, puestos y peligros en el
      detalle). Si la misma medida trae frecuencias distintas se usa la más frecuente (avisa); el REGISTRO EN APP,
      el primero que venga del Excel.
    - *Una por medida, agrupadas por tipo*: lo mismo en grupos Charlas, Capacitaciones, Inspecciones, Protocolos,
      Chequeos, Medidas, Otras (un tipo con una sola medida queda suelto).
    - *Como está el Excel*: una fila con varias medidas = un grupo; las repetidas se cargan cada vez.
    - Recomienda "como está" si no hay repetidas; si las hay, "por tipo" con 12 o más medidas distintas de 2 o más
      tipos, si no "por medida". Motivo: en la IPER de San Agustín 102 medidas son 33 distintas ("Inspección orden y
      aseo" está en 16 filas); cargarlas tal cual pediría 16 inspecciones iguales cada mes y bajaría el %.
  - Columnas opcionales **TIPO** y **REGISTRO EN APP**; si faltan o están en blanco, la app propone. Encabezado
    opcional FECHA INICIO / FECHA TÉRMINO para el período (switch "Usar el período del Excel").
  - Encabezados por sinónimos (ACTIVIDAD…, ACCIÓN, TAREA o TEMA = actividad, DIRIGIDO A = expuestos; línea, modalidad, duración, peligro y
    riesgo van a "Detalle").
  - Avisos (se muestran y se guardan en `cronograma_importaciones.avisos`): fechas fuera del período, MES que no
    calza con la fecha, TIPO o REGISTRO EN APP desconocidos, módulo no habilitado (por subtarea si la fila se
    separa), meses con muchas actividades. Filas sin nombre se omiten; valores 0–31 se ajustan.
  - Opcional: cargar lo "Realizado" como registros `IMPORTADO` (con su fecha si la hay). Reemplazar el Excel
    elimina (lógico) las actividades anteriores solo después de guardar las nuevas.
  - Para clientes: `docs/planificacion/02_en_progreso/cronograma/excel/EJEMPLO_PROGRAMA_TRABAJO.xlsx` (ejemplo completo
    con hoja "Cómo llenar"); `PLANTILLA_PROGRAMA_TRABAJO.xlsx` es la versión corta.
  - **San Agustín** (2026-12-09): `excel/PROGRAMA_TRABAJO_SAN_AGUSTIN_2026-2027.xlsx` (fuera de git), formato FILAS con
    FRECUENCIA: 16 actividades del programa de formación (fechas del PDF, dos corregidas) y 28 medidas de control de
    la IPER con frecuencia y mes de inicio **propuestos** (hoja "Notas"; confirmar con el APR).
  - **IPER de San Agustín con columnas app** (2026-12-09): `excel/Matriz IPER San Agustín Según DS 44 - con columnas
    app.xlsx` (fuera de git): la IPER original sin cambios (logo, formato y hojas intactos) más **REGISTRO EN APP** y
    **FRECUENCIA** (columnas V y W, encabezado azul, lista desplegable) y una nota arriba. Frecuencias: Mensual por
    defecto; Anual los protocolos (MMC, TMERT, RUV, Psicosocial, frío) y "Personal apto físicamente"; Una vez
    demarcar y la botonera; Diaria los chequeos "permanentes" del equipo. Registro: charlas y capacitaciones a
    Registro de Actividad, "Inspección periódica vehículos" a Checklist Vehículos, el resto Evidencia.
- **Cumplimiento**: realizado ÷ planificado hasta el mes en curso, con tope por mes (registrar de más no
  compensa otro mes). Programa por comenzar: nada vence; terminado: vencen todos sus meses. Umbrales
  provisorios: al día ≥ 90%, en riesgo ≥ 70%, atrasado bajo eso.
- **Atrasada**: una actividad de un mes pasado sin hacer se muestra "Atrasada" y se puede realizar igual (cómo
  cuenta en el % es pregunta para el tío).
- **Borrado siempre lógico**: programas y actividades con `eliminado = true`; registros con `estado = 'ANULADO'`
  y motivo. Eliminar un programa pide escribir el nombre del cliente.
- **Quién modificó**: `updated_by` (trigger con `auth.uid()`) en programas y actividades; Info muestra "Modificado por".
- **Historial de cambios** (Info → "Historial de cambios", lo ven todos los que ven el programa): lo escriben
  triggers en `cronograma_cambios`. Anota programa creado/modificado (campo, antes y después)/eliminado,
  actividad agregada a mano/modificada/eliminada, cambio de veces de un mes y cada carga de Excel. Lo que trae el
  Excel no se anota fila por fila (queda la carga).

## Datos

Supabase, sin espejo local: `cronogramas`, `cronograma_tareas`, `cronograma_tarea_metas` (por año y mes),
`cronograma_cumplimientos`, `cronograma_importaciones`, `cronograma_accesos`, `cronograma_cambios` (ver
[esquema](../base-de-datos/esquema-por-modulo.md#cronograma-solo-online)). Script:
`supabase_migration_cronograma_programas_v1.sql` (**aplicado el 2026-12-07** por Mati en el SQL Editor;
verificado: 7 tablas con RLS, 15 políticas, 8 triggers) y `supabase_migration_cronograma_programas_v2.sql` (grupos
y subtareas; **aplicado el 2026-12-07** por Mati en el SQL Editor; verificado: columnas, check, trigger del padre,
política de cumplimientos e historial). `..._v3.sql` (frecuencia): aplicada (verificado 2026-12-11: columna y
historial). `..._v4.sql` (`dias_semana`): **aplicada el 2026-12-11** por Mati (verificado: columna, check e historial). Evidencias en el bucket `evidencias`, carpeta `cronograma/<programa>/<actividad>/`.

Las tablas del sistema anterior (`cronograma_clientes_empresas`, plantillas, planes…) siguen en la base sin uso.

## Pantallas

1. **Programas de trabajo** (lista): resumen, avisos (días que quedan del mes, clientes con atrasos), búsqueda,
   filtro por estado, vista (vigentes y por comenzar / terminados / todos) y tarjeta por programa con su período,
   % y lo pendiente ("2 atrasadas", "3 por hacer ahora"). "Atrasadas" cuenta actividades, no meses. Admin: "Nuevo programa" (cliente + período propuesto).
2. **Detalle** (2026-12-28, antes "Mes" y "Período"): pestañas **Por hacer** (sin elegir mes: "Atrasadas", con los
   meses que faltan en una sola tarjeta por actividad; "Para hacer ahora", con el plazo; "Más adelante" y "Hechas este
   mes", plegables. Una actividad atrasada que además toca ahora sale en las dos primeras; "Realizar" abre su ficha en
   el mes que corresponde. Regla en `Programa.porHacer`), **Actividades** (todas, con buscador si hay más de 8 y una
   frase: "Cada 3 meses · 2 de 4 hechas · Próxima en marzo"; cada grupo como encabezado con sus subtareas) e **Info** (gráfico por mes, cliente, período, actividades por tipo, documento, carga de Excel, quién modificó y
   "Modificar programa" e "Historial de cambios").
3. **Ficha de actividad** (hoja inferior): mes, estado con círculos por vez planificada (S1…S4 en una semanal;
   en una diaria, los días del mes: verde = registrado, borde rojo = correspondía y pasó sin registro), registros con miniatura,
   botón **"Realizar en <módulo>"** o "Realizar: subir evidencia" y, para admin, **"Modificar"**. El **detalle** va en
   su propia sección: "Dónde aplica" si trae áreas (áreas como fichas, hasta 6 + "+N más"; peligros como lista,
   hasta 3 + "y N más"; "Ver todo"), si no "Detalle" (otros campos como etiqueta: valor; texto libre tal cual).
   Se arma separando el texto que deja la carga del Excel (`seccionesDetalle`); la base guarda el mismo texto. Una subtarea
   muestra "Parte de: <grupo>" (vuelve al grupo). La ficha de un **grupo** muestra su avance por mes y sus
   subtareas (al tocar una se abre su ficha); admin: "Agregar subtarea" y "Modificar".
4. **Registrar evidencia**: cámara (no en web), galería o archivo + comentario.
5. **Actividad** (crear/modificar, admin): tres preguntas: "¿Qué se hace?" (el tipo se propone según el nombre),
   "¿Cada cuánto se hace?" (frecuencia, Mensual por defecto al crear, o "Elegir meses"; si es Diaria, "¿Qué días
   corresponde?") y "¿Cómo se registra cuando se hace?". **Más opciones**: N°, fecha programada, responsable, dirigido
   a, qué adjuntar, detalle, grupo. Un grupo solo tiene nombre y datos generales.
6. **Nuevo programa** (admin, 2026-12-28; `armar_programa_screen.dart`), en 3 pasos. **Nada se guarda hasta el botón
   final**; si la carga falla, el programa recién creado se elimina (lógico) y se puede reintentar.
   1. Cliente y cómo armarlo: "Tengo un Excel" (se elige ahí; pregunta por la hoja solo si hay más de una) o "Lo armo
      a mano".
   2. Fechas: las del Excel si las trae. Si no están escritas (FECHA INICIO / FECHA TÉRMINO), avisa que son una
      suposición. También avisa si ya pasaron o si el cliente ya tiene un programa en esas fechas.
   3. Actividades. Con Excel: primero las **dudosas** con su motivo (`dudaDe`: tipo o registro que no se reconoce,
      módulo que la empresa no tiene, sin meses, fecha fuera del programa…) y el registro corregible ahí mismo; después
      las que están listas, cada una con cuándo toca y cómo se registra. Se puede corregir nombre, tipo y registro, o no
      cargarla. Las 3 formas de cargar una IPER aparecen solo si el Excel junta o repite medidas. A mano: la lista de lo
      agregado y "Agregar otra"; no deja crear si alguna quedó sin meses.

   **Cargar Excel** en un programa que ya existe usa los mismos pasos (el 1 es el archivo y, si ya tiene actividades,
   hay que elegir "Reemplazarlas" o "Sumar estas"; reemplazar pide confirmar con la cantidad de actividades y registros).
   Si la carga falla antes de reemplazar, se deshace lo creado y vuelven las fechas anteriores.

En pantalla el cierre sin módulo se llama **"Foto o archivo"**; en el Excel se sigue escribiendo "Evidencia".

## Archivos principales

- `lib/features/cronograma/programas/data/programas_repository.dart` (Supabase)
- `lib/features/cronograma/programas/data/lector_pgr.dart` y `lector_xlsx.dart` (lectura del Excel)
- `lib/features/cronograma/programas/domain/programa.dart` (período, tipos, destinos y cumplimiento)
- `lib/features/cronograma/programas/presentation/screens/`

## Pendientes

- **No publicar** hasta que Mati lo indique (aprobación de superiores). Mati pidió habilitar `CRONOGRAMA_EMPRESAS`
  para JF Innova (2026-12-07), pero en la versión publicada (0.7.10) esa tarjeta abre la pantalla vieja: queda en
  espera de su confirmación. Checklist Vehículos: todavía no.
- Reunión con el tío 2026-12-08: [PREGUNTAS_REUNION.md](../planificacion/02_en_progreso/cronograma/PREGUNTAS_REUNION.md);
  mensaje con las columnas nuevas del Excel: [MENSAJE_TIO_COLUMNAS_EXCEL.md](../planificacion/02_en_progreso/cronograma/MENSAJE_TIO_COLUMNAS_EXCEL.md).
- Vincular un registro ya hecho (borrador finalizado desde Inicio, otros módulos); pantalla para `RESTRINGIDA`; asignar columnas a mano si el Excel trae
  encabezados desconocidos; tarjeta del dashboard ([DASHBOARD.md](../planificacion/02_en_progreso/cronograma/DASHBOARD.md)).
- Código viejo sin uso: `CronogramaEmpresasScreen`, repositorios `cronograma_operativo_repository.dart` y
  `cronograma_templates_repository.dart`.
